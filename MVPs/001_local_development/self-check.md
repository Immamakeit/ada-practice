# 001 로컬 개발환경 직접 확인

- 상태: 구현 완료 · 사용자 확인 일부 통과
- 확인 기준 커밋: `170728e`, `c667e80`, `aa0996d`, `46f050e`, Alire 빌드 환경 커밋
- 예상 소요 시간: 10분

## 준비물

- 프로젝트 루트에서 실행하는 WSL 터미널
- Docker Desktop이 실행 중이고 WSL 통합이 켜져 있어야 한다.
- 웹 브라우저

## 확인 절차

1. 프로젝트 루트에서 `./dev.sh`를 실행하고 `2`를 눌러 서비스를 시작한다.
   - 기대 결과: Ada, 웹, DB 상태가 `가동 중`으로 표시되고 개발 URL이 나온다.
2. 개발 URL을 브라우저에서 연다.
   - 기대 결과: `Ada 관측 로그` 화면과 Ada 관측 출력이 보인다.
3. 메뉴에서 `L`을 눌러 실시간 로그를 열고 `/`를 눌러 `관측`을 입력한다. `C`로 필터를 지우고 `Q`로 메뉴에 돌아온다.
   - 기대 결과: 필터와 일치하는 새 로그가 보이고, 메뉴로 복귀해도 서비스는 계속 가동 중이다.
4. 새 터미널에서 확인용 행을 만든다.
   ```sh
   docker compose exec -T db psql -U ada_practice -d ada_practice -c "CREATE TABLE mvp001_check (id integer PRIMARY KEY, value text NOT NULL)"
   docker compose exec -T db psql -U ada_practice -d ada_practice -c "INSERT INTO mvp001_check VALUES (1, 'kept')"
   ```
   - 기대 결과: 두 명령이 오류 없이 실행된다.
5. TUI에서 `3`으로 중지한 뒤 `2`로 다시 시작한다. 새 터미널에서 다음을 실행한다.
   ```sh
   docker compose exec -T db psql -U ada_practice -d ada_practice -Atc "SELECT value FROM mvp001_check WHERE id = 1"
   ```
   - 기대 결과: 출력이 `kept`다.
6. 브라우저 탭에서 `Ctrl+Shift+R`을 한 번 눌러 최신 갱신 코드를 불러온다. `scripts/local/preview/index.html`의 화면 제목인 `<h1>Ada 관측 로그</h1>`를 잠시 바꾸고 저장한다.
   - 기대 결과: 약 1초 안에 화면 제목이 바뀐다. 브라우저 탭 제목(`<title>`)만 바꾸면 탭 글자만 변하므로 화면 제목을 확인하려면 `<h1>`을 바꾼다.
7. `src/ada_practice.adb`에 Ada 주석 한 줄을 추가하고 저장한 뒤 TUI에서 `L`을 눌러 로그를 확인한다.
   - 기대 결과: Ada 소스 변경 감지 후 Alire 빌드와 재시작이 표시되고 웹의 관측 출력이 다시 시작된다.
8. TUI 메뉴에서 `C`를 눌러 컴파일을 실행하고 완료 문구의 산출물 경로를 확인한다.
   - 기대 결과: 빌드 성공과 `.local/artifacts/ada_practice` 경로가 표시된다.

## 정리

- 확인용 DB 행과 테이블을 제거한다.
  ```sh
  docker compose exec -T db psql -U ada_practice -d ada_practice -c "DROP TABLE mvp001_check"
  ```
- 바꾼 HTML 문구와 Ada 주석은 확인 전 상태로 돌린다. 다른 사용자 변경은 되돌리지 않는다.
- 개발환경을 종료하려면 TUI에서 `3`을 누른다. DB 데이터를 삭제하는 초기화 메뉴 `X`는 사용하지 않는다.

## 확인 기록

- 사용자 확인: 일부 통과
- 확인 결과: 사용자가 웹 화면 갱신 확인을 통과했다. 서비스 시작·로그 흐름과 DB 보존은 구현 검증에서 통과했으나 사용자의 직접 확인은 대기 중이다.
