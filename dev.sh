#!/usr/bin/env bash
set -euo pipefail

project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
artifact_dir="$project_dir/.local/artifacts"
compose_command=(docker compose --project-name ada-practice --project-directory "$project_dir"
                 --file "$project_dir/compose.yaml")

usage() {
  cat <<'HELP'
ada-practice 로컬 개발 환경

  ./dev.sh             대화형 메뉴
  ./dev.sh setup       개발 이미지 빌드 후 시작
  ./dev.sh start       시작 (up도 가능)
  ./dev.sh stop        중지 (down도 가능)
  ./dev.sh restart     재시작
  ./dev.sh remove      컨테이너와 네트워크 제거, 빌드 볼륨 유지
  ./dev.sh reset       확인 후 프로젝트의 컨테이너, 네트워크, 볼륨 삭제
  ./dev.sh status      컨테이너 상태 확인
  ./dev.sh logs [-f]   최근 로그 확인, -f로 계속 보기
  ./dev.sh build       개발 이미지 빌드 후 .local/artifacts에 보관
  ./dev.sh compile     Ada 컴파일 후 .local/artifacts에 실행 파일 보관
  ./dev.sh run         Ada 코드 빌드 후 한 번 실행
  ./dev.sh user ...    AWA 사용자 관리 명령 (서비스 시작 후 사용)
  ./dev.sh admin create|recover 이메일  최초 관리자 생성 또는 복구
  ./dev.sh migrate     AWA 데이터베이스 스키마 적용
  ./dev.sh shell       임시 개발 컨테이너에서 Bash 열기
  ./dev.sh volumes     이 프로젝트의 볼륨만 표시
HELP
}

compose() {
  "${compose_command[@]}" "$@"
}

compose_exec() {
  exec "${compose_command[@]}" "$@"
}

dev_confirm_reset() {
  local answer
  printf 'ada-practice의 컨테이너와 네트워크, 다음 데이터 볼륨을 삭제합니다.\n'
  printf '  ada-practice-build\n  ada-practice-postgres-data\n  ada-practice-mailpit-data\n'
  printf '계속하려면 y를 누른 뒤 Enter를 누르세요 [y/N] '
  IFS= read -r answer && [[ $answer == [yY] ]]
}

dev_compile() (
  local temporary
  if ! docker image inspect ada-practice-dev:latest >/dev/null 2>&1; then
    compose build ada || return
  fi
  mkdir -p -- "$artifact_dir" || return
  temporary="$(mktemp "$artifact_dir/.ada_practice.XXXXXX")" || return
  trap 'rm -f -- "$temporary"' EXIT
  compose run --rm --no-deps -T ada bash /workspace/scripts/local/ada-dev export > "$temporary" || return
  if [[ ! -s $temporary ]]; then
    printf '컴파일 결과 파일이 비어 있습니다.\n' >&2
    return 1
  fi
  chmod +x -- "$temporary" && mv -f -- "$temporary" "$artifact_dir/ada_practice"
)

dev_build() (
  local temporary
  compose build ada || return
  mkdir -p -- "$artifact_dir" || return
  temporary="$(mktemp "$artifact_dir/.ada-practice-dev.XXXXXX")" || return
  trap 'rm -f -- "$temporary"' EXIT
  docker image save ada-practice-dev:latest | gzip -1 > "$temporary" || return
  mv -f -- "$temporary" "$artifact_dir/ada-practice-dev.tar.gz"
)

dev_result() {
  local address
  case "$1" in
    setup|start|up|restart)
      address="$(compose port preview 5173)" || return
      [[ -n $address ]] || return 1
      printf '개발 URL  http://%s/\n' "$address"
      ;;
    compile) printf '실행 파일  %s/ada_practice\n' "$artifact_dir" ;;
    build) printf '이미지 파일  %s/ada-practice-dev.tar.gz\n' "$artifact_dir" ;;
  esac
}

dev_operation() {
  local invoke="$1" command="$2"
  shift 2
  case "$command" in
    setup|start|up) "$invoke" up --build --detach --wait --wait-timeout 45 ;;
    stop|down) "$invoke" stop ;;
    restart) "$invoke" up --build --detach --force-recreate --wait --wait-timeout 45 ;;
    remove) "$invoke" down ;;
    reset) "$invoke" down --volumes ;;
    status) "$invoke" ps --all ;;
    logs) "$invoke" logs --tail 200 "$@" ;;
    build) dev_build ;;
    compile) dev_compile ;;
    run) "$invoke" run --rm --no-deps -T ada ada-dev run ;;
    user) "$invoke" run --rm --no-deps -T ada ada-dev user "$@" ;;
    admin) "$invoke" run --rm --no-deps -T ada ada-dev admin "$@" ;;
    migrate) "$invoke" run --rm --no-deps -T ada ada-dev migrate ;;
    shell) "$invoke" run --rm --no-deps ada bash ;;
    volumes) docker volume ls --filter label=com.docker.compose.project=ada-practice ;;
  esac
}

main() {
  local command="${1:-menu}"
  if (($#)); then shift; fi

  case "$command" in
    help|-h|--help) usage; return ;;
    menu)
      if [[ -t 0 && -t 1 ]]; then
        source "$project_dir/scripts/local/tui.sh"
        dev_menu
      else
        usage
      fi
      return
      ;;
    setup|start|up|stop|down|restart|remove|reset|status|logs|build|compile|run|user|admin|migrate|shell|volumes) ;;
    *)
      printf '알 수 없는 명령입니다. %s\n' "$command" >&2
      usage >&2
      return 2
      ;;
  esac

  if ! docker compose version >/dev/null 2>&1; then
    printf 'WSL에서 Docker Compose를 실행할 수 있는지 확인하세요.\n' >&2
    return 1
  fi

  if [[ $command == reset ]] && ! dev_confirm_reset; then
    printf '초기화를 취소했습니다.\n'
    return
  fi

  dev_operation compose "$command" "$@"
  dev_result "$command"
}

main "$@"
