# 005 공용 항적 재생 직접 확인

- 상태: 일부 구현 · Ada 저장소의 항공기별 기간 조회와 재생 제어기
- 확인 기준 커밋: `31483f7`, `e2ada00`
- 예상 소요 시간: 3분

## 준비물

- 실행 중인 개발환경: `./dev.sh start`
- 컨테이너 안에서 Ada 테스트를 빌드할 수 있는 Alire 설정

## 확인 절차

1. Ada 저장소와 재생 제어기 확인을 실행한다: `docker compose exec -T ada sh -lc 'export ALIRE_SETTINGS_DIR=/build/alire/settings; export MAKEFLAGS=DEBUG=false; cd /workspace; alr exec -- gprbuild -P tests/ada/ada_practice_tests.gpr -XUTIL_TIME_64=no --relocate-build-tree=/build --root-dir=/workspace && /build/bin/track_observations_test'`.
   - 기대 결과: 테스트 관측값이 저장되고 ICAO24·원본 시각 범위로 검색된다. 고정 시각 재생 테스트에서 속도 배율, 일시정지, 시간 이동과 범위 끝 정지가 검증된다. 테스트 자료는 실행 후 삭제된다.
2. 웹 화면의 재생·일시 정지·시간 이동·속도 변경을 차례로 실행한다.
   - 기대 결과: 선택한 시간과 속도가 반영되고 지도 표식이 저장 좌표를 따라 움직인다.
3. 기록이 없는 시간 구간을 검색하고 재생한다.
   - 기대 결과: 존재하지 않는 위치를 보간하지 않고 데이터 없음 상태를 표시한다.

## 정리

- 자동화 확인에서 만든 테스트 항적은 실행 종료 전에 삭제된다.

## 확인 기록

- 사용자 확인: 대기
- 실패 내용 및 재확인 기록:
