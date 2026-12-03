# 005 공용 항적 재생 직접 확인

- 상태: 일부 구현 · Ada 저장소의 항공기별 기간 조회, 재생용 JSON API와 재생 제어기
- 확인 기준 커밋: `31483f7`, `2752eeb`, `e2ada00`
- 예상 소요 시간: 3분

## 준비물

- 실행 중인 개발환경: `./dev.sh start`
- 컨테이너 안에서 Ada 테스트를 빌드할 수 있는 Alire 설정

## 확인 절차

1. Ada 저장소와 재생 제어기 확인을 실행한다: `docker compose exec -T ada sh -lc 'export ALIRE_SETTINGS_DIR=/build/alire/settings; export MAKEFLAGS=DEBUG=false; cd /workspace; alr exec -- gprbuild -P tests/ada/ada_practice_tests.gpr -XUTIL_TIME_64=no --relocate-build-tree=/build --root-dir=/workspace && /build/bin/track_observations_test'`.
   - 기대 결과: 테스트 관측값이 저장되고 ICAO24·원본 시각 범위로 검색된다. 고정 시각 재생 테스트에서 속도 배율, 일시정지, 시간 이동과 범위 끝 정지가 검증된다. 테스트 자료는 실행 후 삭제된다.
2. 시험 항적을 추가한다: `docker compose exec -T db psql -U ada_practice -d ada_practice -c "INSERT INTO radar_track_observation (icao24,callsign,origin_country,observed_at,last_contact_at,longitude,latitude,baro_altitude,on_ground,velocity,true_track,vertical_rate,geo_altitude,squawk,spi,position_source,category,collected_at) VALUES ('c0ffee','REPLAYTEST','Test',now(),now(),129.0,35.1,10000,false,220,90,0,10000,'0000',false,0,1,now());"`.
3. 로그인한 뒤 `http://localhost:8080/radar/`를 열고 브라우저 개발자 도구의 콘솔에서 `fetch('/radar/replay?icao24=c0ffee&from='+Math.floor(Date.now()/1000-60)+'&until='+Math.floor(Date.now()/1000+60)).then(async r=>({status:r.status,body:await r.text()})).then(console.log)`을 실행한다. 로그아웃한 시크릿 창에서 같은 API 주소를 열고, 로그인 창 콘솔에서 `fetch('/radar/replay?icao24=c0ffee&from=2&until=1').then(r=>r.status).then(console.log)`을 실행한다.
   - 기대 결과: 로그인 요청은 HTTP 200과 `REPLAYTEST` 항적이 든 JSON 배열을 반환하고, 로그아웃 요청은 로그인 화면으로 이동하며, 시작 시각이 종료 시각보다 늦은 요청은 HTTP 400이다.
4. 웹 화면의 재생·일시 정지·시간 이동·속도 변경을 차례로 실행한다.
   - 기대 결과: 선택한 시간과 속도가 반영되고 지도 표식이 저장 좌표를 따라 움직인다.
5. 기록이 없는 시간 구간을 검색하고 재생한다.
   - 기대 결과: 존재하지 않는 위치를 보간하지 않고 데이터 없음 상태를 표시한다.

## 정리

- 자동화 확인에서 만든 테스트 항적은 실행 종료 전에 삭제된다.
- API 확인용 항적은 정리한다: `docker compose exec -T db psql -U ada_practice -d ada_practice -c "DELETE FROM radar_track_observation WHERE icao24='c0ffee' AND callsign='REPLAYTEST';"`.

## 확인 기록

- 사용자 확인: 대기
- 실패 내용 및 재확인 기록:
