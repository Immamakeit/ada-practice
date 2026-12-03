# 006 공용 항적 보관 한도 직접 확인

- 상태: 구현 완료 · 사용자 직접 확인 대기
- 확인 기준 커밋: `93629a7`, `c1098a5`, `7ca09ee`, `ed3b22d`
- 예상 소요 시간: 5분 + 자동 정리 대기 최대 1분

## 준비물

- 실행 중인 개발환경: `./dev.sh start`
- 관리자와 일반 사용자 계정. 계정 준비는 [002 계정 직접 확인](../002_accounts_personal_settings/self-check.md)을 따른다.
- 로컬 PostgreSQL 접속이 가능한 개발환경

## 확인 절차

1. 관리자로 로그인해 `http://localhost:8080/radar/retention-settings`를 연다. 기존 설정이 있으면 값을 기록해 둔다. 최대 보관 기간에 `36500`, 최대 항적 용량에 `9223372036854775807`을 입력하고 `보관 한도 저장`을 누른 뒤 새로고침한다.
   - 기대 결과: 저장 완료 안내가 나오고 두 값이 다시 표시된다. 이 임시 정책은 100년보다 오래된 자료만 대상으로 하며 크기 제한은 사실상 테스트에서 작동하지 않도록 큰 값으로 설정한다.
2. 일반 사용자로 로그인해 같은 주소를 연다.
   - 기대 결과: HTTP 403으로 거부된다. 비로그인 상태에서는 로그인 화면으로 이동한다.
3. 실제 앱 자동 작업을 확인할 시험 항적을 추가한다: `docker compose exec -T db psql -U ada_practice -d ada_practice -c "INSERT INTO radar_track_observation (icao24,callsign,origin_country,observed_at,last_contact_at,longitude,latitude,baro_altitude,on_ground,velocity,true_track,vertical_rate,geo_altitude,squawk,spi,position_source,category,collected_at) VALUES ('e0e0e0','OLDTEST','Test',now()-interval '36501 days',now()-interval '36501 days',129.0,35.1,10000,false,220,90,0,10000,'0000',false,0,1,now()-interval '36501 days');"`.
4. 최대 1분 기다린 뒤 관리 화면을 새로고침한다. DB에서 시험 행이 없어졌는지 확인한다: `docker compose exec -T db psql -U ada_practice -d ada_practice -c "SELECT COUNT(*) FROM radar_track_observation WHERE icao24='e0e0e0' AND callsign='OLDTEST';"`.
   - 기대 결과: 조회 결과는 `0`이고, 화면의 최근 정리 결과는 `completed`, 삭제 `1건`으로 표시된다. 실행 시각과 전후 사용량도 확인할 수 있다.
5. 기간 만료와 용량 한도, 결과 저장, 사용자·개인 설정 보존을 임시 테이블로 검증한다: `docker compose exec -T ada sh -lc 'export ALIRE_SETTINGS_DIR=/build/alire/settings; export MAKEFLAGS=DEBUG=false; cd /workspace; alr exec -- gprbuild -P tests/ada/retention_test.gpr -XUTIL_TIME_64=no --relocate-build-tree=/build --root-dir=/workspace && /build/bin/retention_test'`.
   - 기대 결과: `항적 보관 정리 테스트 통과`가 출력된다. 오래된 행이 먼저 삭제되고 최신 행이 용량 한도 안에서 보존되며, 사용자 계정과 개인 설정의 지문이 정리 전후 동일하다. 이 검증은 임시 테이블을 사용해 실제 항적·계정 데이터를 바꾸지 않는다.

## 정리

- 남아 있는 시험 항적을 제거한다: `docker compose exec -T db psql -U ada_practice -d ada_practice -c "DELETE FROM radar_track_observation WHERE icao24='e0e0e0' AND callsign='OLDTEST';"`.
- 기존 보관 설정을 기록했다면 관리자 화면에서 원래 값으로 복원한다. 이전에 설정이 없었다면 `docker compose exec -T db psql -U ada_practice -d ada_practice -c "DELETE FROM radar_retention_config WHERE id = 1;"`를 실행한다.
- 정리 결과 요약은 관리자 화면에서 확인할 수 있도록 남겨 둔다.

## 확인 기록

- 사용자 확인: 대기
- 실패 내용 및 재확인 기록:
