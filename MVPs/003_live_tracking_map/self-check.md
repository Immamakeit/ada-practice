# 003 실시간 항적 지도 탐색 직접 확인

- 상태: 실데이터 연동 미완료 · 관리자 설정 및 관제 화면 시안 제공
- 확인 기준 커밋: `7c6e35a`, `23fcfb5`
- 예상 소요 시간: 구현 후 산정

## 준비물

- 실행 중인 개발환경: `./dev.sh start`
- 관리 계정과 일반 계정. 처음 만들 때는 [002 계정 직접 확인 1~4단계](../002_accounts_personal_settings/self-check.md)를 따른다.
- OpenSky API 설정이 준비된 로컬 개발환경
- 브라우저와 DB 접속 명령

## 확인 절차

각 항목은 대응 구현 단위가 완료된 뒤 확인한다. 아직 미구현인 항목은 구현과 함께 절차를 갱신한다.

### 관제 화면 시안

1. 개발환경을 시작하고 브라우저에서 `http://127.0.0.1:5173/radar`를 연다.
2. 지도에서 `KAL 082`와 다른 항공기 표식을 차례로 선택한다.
   - 기대 결과: 선택 표식과 오른쪽 상세 정보가 선택한 항공기에 맞춰 바뀐다.
3. 검색창에 `ANA`를 입력한 뒤 지우고, `지상` 필터를 선택한다.
   - 기대 결과: 검색어 또는 상태에 맞는 표식과 표시 수가 갱신된다. 검색어를 지우고 `전체`를 선택하면 표식 전체가 돌아온다.
4. 하단 타임라인을 움직이고 재생·일시 정지, `+10`·`−10`, 속도 선택, 지도 확대·축소를 조작한다.
   - 기대 결과: 관측 시각과 지도 확대가 바뀌고 재생을 멈출 수 있다.
5. 상단 `시안 데이터` 표시와 지도 아래 안내 문구를 확인한다.
   - 기대 결과: 위치와 항적이 화면 시안용 샘플이며 OpenSky 실데이터가 아님을 알 수 있다.

이 절차는 화면 시안의 상호작용만 확인한다. 실제 OpenSky 수집과 로그인 기반 항적 API 연결은 아래 실데이터 절차에서 별도로 확인한다.

1. 관리자로 로그인해 `http://localhost:8080/radar/collection-settings`를 연다. 최소 위도 `32.0`, 최대 위도 `40.0`, 최소 경도 `124.0`, 최대 경도 `132.0`, 수집 주기 `60`초를 저장한다. 페이지를 새로고침하고 입력값을 확인한다. 일반 사용자 계정으로 같은 주소를 연다.
   - 기대 결과: 관리자 화면에 다섯 값이 복원된다. 일반 사용자는 HTTP 403으로 거부된다. DB의 `radar_collection_config`에는 설정 한 행이 있다.
2. Ada 관측값 검증·DB 저장 테스트를 실행한다: `docker compose exec -T ada sh -lc 'export ALIRE_SETTINGS_DIR=/build/alire/settings; export MAKEFLAGS=DEBUG=false; cd /workspace; alr exec -- gprbuild -P tests/ada/ada_practice_tests.gpr -XUTIL_TIME_64=no --relocate-build-tree=/build --root-dir=/workspace && /build/bin/track_observations_test'`.
   - 기대 결과: OpenSky 상태 벡터 JSON의 정상 위치와 누락 좌표가 올바르게 변환되고, 잘못된 ICAO24·좌표는 거부된다. 중복 저장은 한 행으로 유지되며 원본 시각·수집 시각과 항공기별 시간 범위 조회가 확인된다. 테스트 관측값은 실행 종료 전에 삭제된다.
3. 지도 API에 테스트 위치를 넣는다: `docker compose exec -T db psql -U ada_practice -d ada_practice -c "INSERT INTO radar_track_observation (icao24,callsign,origin_country,observed_at,last_contact_at,longitude,latitude,baro_altitude,on_ground,velocity,true_track,vertical_rate,geo_altitude,squawk,spi,position_source,category,collected_at) VALUES ('c0ffee','MAPTEST','Test',now()-interval '2 seconds',now()-interval '1 second',129.0,35.1,10000,false,220,90,0,10000,'0000',false,0,1,now());"`.
   로그인한 브라우저에서 `http://localhost:8080/radar/observations?min_latitude=32&max_latitude=40&min_longitude=124&max_longitude=132`를 연다. 로그아웃된 시크릿 창에서 같은 주소를 연 뒤, 로그인한 창에서 위도 `91`~`100`으로 바꿔 다시 연다.
   - 기대 결과: 로그인 사용자는 `c0ffee`와 위도 `35.1`, 경도 `129.0`이 든 JSON 배열을 본다. 로그아웃 사용자는 로그인 화면으로 이동하고, 잘못된 좌표 범위는 HTTP 400으로 거부된다.
4. 수집을 시작하고 성공·제한·오류 상태를 확인한다.
   - 기대 결과: 응답 제한과 연결 오류가 구분되고 마지막 성공 시각을 확인할 수 있다.
5. 수집된 위치를 DB에서 확인하고 지도를 연다.
   - 기대 결과: 원본 시각과 수집 시각이 구별되며 위치가 있는 항공기만 지도에 표시된다.
6. 표식, 검색, 기본 필터와 사용자 표시 영역을 조작한다.
   - 기대 결과: 항공기 상세가 보이고 사용자 화면 영역은 관리자 수집 설정에 영향을 주지 않는다.

## 정리

- 테스트 위치를 제거한다: `docker compose exec -T db psql -U ada_practice -d ada_practice -c "DELETE FROM radar_track_observation WHERE icao24='c0ffee' AND callsign='MAPTEST';"`.

## 확인 기록

- 사용자 확인: 대기
- 실패 내용 및 재확인 기록:
