#!/usr/bin/env bash

dev_keys=(2 3 4 l r c b x)
dev_actions=(start stop restart logs run compile build reset)
dev_labels=('시작' '중지' '재시작' '로그' '예제 실행' '컴파일' '이미지 빌드' '로컬 Docker 데이터 초기화')
dev_results=('시작됨' '중지됨' '재시작됨' '' '예제 실행 완료' '컴파일 완료' '이미지 빌드 완료' '초기화 완료')

dev_status() {
  local containers service state health ada=absent preview=absent db=absent
  local ada_health='' preview_health='' db_health='' summary
  if ! containers="$(compose ps --all --format '{{.Service}} {{.State}} {{.Health}}' 2>&1)"; then
    printf 'unavailable\n%s\n' "$containers"
    return
  fi

  while read -r service state health; do
    case "$service" in
      ada) ada="${state:-absent}"; ada_health="$health" ;;
      preview) preview="${state:-absent}"; preview_health="$health" ;;
      db) db="${state:-absent}"; db_health="$health" ;;
    esac
  done <<< "$containers"

  dev_service_state() {
    local service_state="$1" service_health="$2"
    case "$service_state:$service_health" in
      running:unhealthy) printf '점검 필요' ;;
      running:starting) printf '시작 중' ;;
      running:*) printf '가동 중' ;;
      created:*) printf '시작 대기' ;;
      restarting:*) printf '재시작 중' ;;
      paused:*) printf '일시 정지' ;;
      exited:*|dead:*|absent:*) printf '중지됨' ;;
      *) printf '%s' "$service_state" ;;
    esac
  }

  summary="Ada  $(dev_service_state "$ada" "$ada_health") · 웹  $(dev_service_state "$preview" "$preview_health") · DB  $(dev_service_state "$db" "$db_health")"
  if [[ $ada == running && $preview == running && $db == running && $preview_health != starting && $preview_health != unhealthy && $db_health != starting && $db_health != unhealthy ]]; then
    printf 'running\n%s\n' "$summary"
  elif [[ $ada == absent && $preview == absent && $db == absent ]] || [[ $ada == exited && $preview == exited && $db == exited ]]; then
    printf 'exited\n%s\n' "$summary"
  elif [[ $ada == starting || $preview == starting || $db == starting || $ada == restarting || $preview == restarting || $db == restarting || $preview_health == starting || $db_health == starting ]]; then
    printf 'starting\n%s\n' "$summary"
  else
    printf 'partial\n%s\n' "$summary"
  fi
}

dev_style() {
  if [[ ${TERM:-dumb} != dumb && -z ${NO_COLOR:-} ]]; then
    printf '\033[%sm%s\033[0m' "$1" "$2"
  else
    printf '%s' "$2"
  fi
}

dev_header() {
  local state="${1%%$'\n'*}" details='' badge tone
  [[ $1 == *$'\n'* ]] && details="${1#*$'\n'}"
  case "$state" in
    running) badge='● 가동 중'; tone=32 ;;
    starting) badge='● 개발 URL 준비 중'; tone=33 ;;
    partial) badge='● 일부 서비스만 가동 중'; tone=33 ;;
    created) badge='○ 시작 대기'; tone=33 ;;
    exited|dead|absent) badge='○ 중지됨'; tone=90 ;;
    restarting) badge='● 재시작 중'; tone=33 ;;
    paused) badge='○ 일시 정지'; tone=33 ;;
    unavailable) badge='● Docker 연결 실패'; tone=31 ;;
    *) badge="$state"; tone=33 ;;
  esac
  if [[ ${TERM:-dumb} != dumb ]]; then
    printf '\033[H\033[2J'
  fi
  printf '\n  '
  dev_style '1;36' 'ada-practice'
  printf '  로컬 Docker 제어\n'
  printf '  ──────────────────────────────────\n'
  printf '  상태  '
  dev_style "$tone" "$badge"
  printf '\n'
  if [[ -n $details && $state != unavailable ]]; then
    printf '  서비스  %s\n' "$details"
  fi
  if [[ $state == unavailable && $1 == *$'\n'* ]]; then
    printf '  %s\n' "${1#*$'\n'}"
  fi
}

dev_draw_menu() {
  local status="$1" selected="$2" feedback="$3" index line
  dev_header "$status"
  for index in "${!dev_actions[@]}"; do
    case "$index" in
      0) printf '\n  서비스\n' ;;
      4) printf '\n  개발 작업\n' ;;
    esac
    printf -v line '[%s]  %s' "${dev_keys[index]^^}" "${dev_labels[index]}"
    if ((index == selected)); then
      printf '  '
      dev_style '1;36' "› $line"
      printf '\n'
    else
      printf '    %s\n' "$line"
    fi
  done

  if [[ -n $feedback ]]; then
    printf '\n  최근 작업  %s\n' "$feedback"
  fi
  printf '\n  ↑ ↓ 이동   Enter 실행   Q 닫기'
  if [[ -s $session_dir/output ]]; then
    printf '   D 작업 출력'
  fi
  printf '\n'
}

dev_log_screen() {
  local log_fd filter='' needle='' input='' key read_status line partial=''
  local status='' fresh_status stream='연결 중' next_status=0 dirty=true interrupted=false
  local capacity=300 stored=0 next=0 batch index offset size rows
  local -a history=() visible=()
  size="$(tput lines 2>/dev/null)" || size=24
  [[ $size =~ ^[0-9]+$ ]] || size=24
  rows=$((size > 12 ? size - 10 : 2))

  # 파일 디스크립터로 새 로그를 받고 최근 300줄만 메모리에 보관한다.
  exec {log_fd}<>"$session_dir/stream"
  (compose_exec logs --follow --tail 200 --no-color ada) >"$session_dir/stream" 2>&1 &
  child_pid=$!
  trap 'interrupted=true' INT

  while [[ $interrupted == false ]]; do
    if ((SECONDS >= next_status)); then
      fresh_status="$(dev_status)"
      if [[ $status != "$fresh_status" ]]; then
        status="$fresh_status"
        dirty=true
      fi
      next_status=$((SECONDS + 2))
    fi

    for ((batch = 0; batch < 128; batch++)); do
      read -t 0 -u "$log_fd" || break
      if IFS= read -r -t 0.02 -u "$log_fd" line; then
        history[next]="$partial$line"
        partial=''
        next=$(((next + 1) % capacity))
        if ((stored < capacity)); then stored=$((stored + 1)); fi
        dirty=true
      else
        partial+="$line"
        break
      fi
    done

    if ! kill -0 "$child_pid" 2>/dev/null; then
      if [[ $stream != '연결 종료' ]]; then dirty=true; fi
      stream='연결 종료'
    elif [[ $stream != '받는 중' ]]; then
      stream='받는 중'
      dirty=true
    fi

    if [[ $dirty == true ]]; then
      dev_header "$status"
      printf '\n  로그  ·  %s\n' "$stream"
      printf '  필터  %s\n' "${filter:-전체}"
      printf '  / 필터 입력   C 필터 해제   Q 또는 Ctrl+C 돌아가기\n\n'

      visible=()
      for ((offset = 1; offset <= stored && ${#visible[@]} < rows; offset++)); do
        index=$(((next + capacity - offset) % capacity))
        line="${history[index]}"
        if [[ ${line,,} == *"$needle"* ]]; then
          visible+=("$line")
        fi
      done

      if ((${#visible[@]} == 0)); then
        printf '  %s\n' '표시할 로그가 없습니다.'
      else
        for ((index = ${#visible[@]} - 1; index >= 0; index--)); do
          line="${visible[index]}"
          printf '%s\n' "${line//[[:cntrl:]]/}"
        done
      fi
      dirty=false
    fi

    if read -rsn 1 -t 0.2 key; then
      case "$key" in
        q|Q) break ;;
        c|C) filter=''; needle=''; dirty=true ;;
        /)
          if [[ ${TERM:-dumb} != dumb ]]; then printf '\033[?25h'; fi
          printf '\n  검색어 (빈 값은 전체) '
          if IFS= read -r -e -i "$filter" input; then
            filter="$input"
            needle="${filter,,}"
          fi
          if [[ ${TERM:-dumb} != dumb ]]; then printf '\033[?25l'; fi
          dirty=true
          ;;
      esac
    else
      read_status=$?
      ((read_status > 128)) || break
    fi
  done

  kill "$child_pid" 2>/dev/null || true
  wait "$child_pid" 2>/dev/null || true
  child_pid=''
  exec {log_fd}>&-
  trap ':' INT
}

dev_run_task() {
  local command="$1" label="$2" success="$3" started="$SECONDS" result location
  (
    export COMPOSE_ANSI=never COMPOSE_PROGRESS=plain BUILDKIT_PROGRESS=plain
    dev_operation compose_exec "$command"
  ) </dev/null >"$session_dir/output" 2>&1 &
  child_pid=$!

  while kill -0 "$child_pid" 2>/dev/null; do
    dev_header "$(dev_status)"
    printf '\n  %s 진행 중  ·  %s초\n' "$label" "$((SECONDS - started))"
    read -rsn 1 -t 1 || true
  done

  if wait "$child_pid"; then
    if location="$(dev_result "$command" 2>>"$session_dir/output")"; then
      feedback="$success"
      if [[ -n $location ]]; then
        feedback+=$'\n'"  $location"
      fi
    else
      feedback="$success · 개발 URL 확인 실패 (D로 출력 확인)"
    fi
  else
    result=$?
    feedback="$label 실패 (종료 코드 $result)"
    if [[ -s $session_dir/output ]]; then
      feedback+=' · D로 출력 확인'
    fi
  fi
  child_pid=''
}

dev_menu_cleanup() {
  if [[ -n $child_pid ]]; then
    kill "$child_pid" 2>/dev/null || true
    wait "$child_pid" 2>/dev/null || true
  fi
  if [[ ${TERM:-dumb} != dumb ]]; then
    printf '\033[?25h\033[?1049l'
  fi
  rm -f -- "$session_dir/output" "$session_dir/stream"
  rmdir -- "$session_dir"
}

dev_menu() {
  local session_dir child_pid='' feedback='' status previous_status=''
  local key sequence command index read_status label
  local selected=-1 dirty=true count="${#dev_actions[@]}"
  session_dir="$(mktemp -d)" || return 1
  if ! mkfifo "$session_dir/stream"; then
    rmdir -- "$session_dir"
    return 1
  fi

  trap ':' INT
  trap 'dev_menu_cleanup' EXIT
  trap 'exit 143' TERM
  if [[ ${TERM:-dumb} != dumb ]]; then
    printf '\033[?1049h\033[?25l'
  fi

  while true; do
    status="$(dev_status)"
    if ((selected < 0)); then
      case "$status" in
        running|restarting) selected=3 ;;
        *) selected=0 ;;
      esac
    fi
    if [[ $dirty == true || $status != "$previous_status" ]]; then
      dev_draw_menu "$status" "$selected" "$feedback"
      previous_status="$status"
      dirty=false
    fi

    if read -rsn 1 -t 2 key; then
      :
    else
      read_status=$?
      ((read_status > 128)) && continue
      break
    fi

    case "$key" in
      q|Q) break ;;
      d|D)
        if [[ -s $session_dir/output ]]; then
          dev_header "$status"
          printf '\n  최근 작업 출력  ·  마지막 12줄\n\n'
          tail -n 12 -- "$session_dir/output"
          printf '\n  아무 키나 누르면 돌아갑니다.\n'
          read -rsn 1 || true
          dirty=true
        fi
        continue
        ;;
      $'\033')
        if read -rsn 2 -t 0.1 sequence; then
          case "$sequence" in
            '[A'|OA) selected=$(((selected + count - 1) % count)); dirty=true ;;
            '[B'|OB) selected=$(((selected + 1) % count)); dirty=true ;;
          esac
        fi
        continue
        ;;
    esac

    if [[ -n $key ]]; then
      [[ $key == [fF] ]] && key=l
      for index in "${!dev_keys[@]}"; do
        [[ ${key,,} == "${dev_keys[index]}" ]] && break
      done
      [[ ${key,,} == "${dev_keys[index]}" ]] || continue
      selected="$index"
    fi
    command="${dev_actions[selected]}"
    label="${dev_labels[selected]}"
    dirty=true

    case "$command" in
      logs) dev_log_screen ;;
      reset)
        dev_header "$status"
        printf '\n  %s\n\n' "$label"
        if [[ ${TERM:-dumb} != dumb ]]; then printf '\033[?25h'; fi
        if dev_confirm_reset; then
          if [[ ${TERM:-dumb} != dumb ]]; then printf '\033[?25l'; fi
          dev_run_task reset "$label" "${dev_results[selected]}"
          selected=-1
        else
          if [[ ${TERM:-dumb} != dumb ]]; then printf '\033[?25l'; fi
          feedback='초기화 취소'
        fi
        ;;
      *)
        if [[ $command == start && $status == absent ]]; then command=setup; fi
        dev_run_task "$command" "$label" "${dev_results[selected]}"
        case "$command" in
          setup|start|stop|restart) selected=-1 ;;
        esac
        ;;
    esac
  done

  dev_menu_cleanup
  trap - INT TERM EXIT
}
