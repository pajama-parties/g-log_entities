-- 시드 센서 측정값 이어 넣기 (마이그레이션이 아님)
--
-- 시드로 넣은 센서(GL-SEED-*, GL-U32-*)와 시연 계정(test@test.test)의 센서는 실제로 값을 계속 보내지 않으므로,
-- 그대로 두면 2시간 뒤 오프라인이 된다.
-- 이 파일을 주기적으로 실행하면 센서마다 마지막 측정 이후 비어 있는 시간을 1시간 간격 값으로 채우고
-- 센서의 마지막 수신 시각과 화분의 현재 수분을 갱신한다. 여러 번 실행해도 이미 채운 시간은 다시 넣지 않는다.
--
-- 값은 dev-seed.sql과 같은 방식: 1시간에 0.35~0.85%씩 마르고, 건조 기준보다 8 넘게 내려가면 절반 확률로 물을 줌(+35)
-- 한 번에 최대 7일까지만 채운다.
--
-- 시연 계정(test@test.test)은 센서마다 보여 줄 상태를 아래 demo_modes에 정해 두고 그 상태를 유지한다.
--   DRY: 건조 기준보다 약 8 낮게, WET: 과습 기준보다 약 10 높게, OK: 적정 범위 가운데 (물주기 없음, ±1 흔들림)
--   OFFLINE: 값을 채우지 않음 → 2시간 뒤 오프라인 (센서 신호 끊김 알림도 서비스가 만듦)
--
-- 운영 서버(cron, 30분마다):
--   */30 * * * * docker exec -i glog-postgres-1 sh -c 'psql -q -U "$POSTGRES_USER" -d "$POSTGRES_DB" -v ON_ERROR_STOP=1' < /home/sunbak/g-log/scripts/seed-heartbeat.sql
-- (서버의 파일은 이 파일을 복사한 것. 이 파일을 고치면 서버의 파일도 바꿔 줄 것)

BEGIN;
DO $$
DECLARE
  d record;
  v numeric; t timestamptz; lo int; hi int;
  last_v int; last_st text; last_at timestamptz; added int := 0;
  mode text; target numeric;
  demo_modes jsonb := '{
    "GL-5951": "OK",  "GL-5955": "OK",  "GL-5957": "OK",
    "GL-5952": "DRY", "GL-5954": "DRY", "GL-5958": "DRY",
    "GL-5953": "WET", "GL-5959": "WET",
    "GL-5956": "OFFLINE"
  }';
BEGIN
  FOR d IN
    SELECT dv.device_id, dv.serial_number, dv.plant_id, dv.battery_level, p.dry_threshold, p.wet_threshold
    FROM service.devices dv
    JOIN service.plants p ON p.plant_id = dv.plant_id AND p.deleted_at IS NULL
    WHERE dv.serial_number LIKE 'GL-SEED-%' OR dv.serial_number LIKE 'GL-U32-%'
       OR dv.user_id IN (SELECT user_id FROM auth.users WHERE email = 'test@test.test') -- 시연 계정
    FOR UPDATE OF dv
  LOOP
    lo := d.dry_threshold; hi := d.wet_threshold;
    mode := demo_modes ->> d.serial_number;
    IF mode = 'OFFLINE' THEN CONTINUE; END IF;
    target := CASE mode WHEN 'DRY' THEN lo - 8 WHEN 'WET' THEN least(97, hi + 10) WHEN 'OK' THEN (lo + hi) / 2.0 END;
    SELECT r.moisture_percent, r.measured_at INTO v, t
    FROM service.sensor_readings r WHERE r.device_id = d.device_id
    ORDER BY r.measured_at DESC LIMIT 1;
    v := coalesce(v, (lo + hi) / 2.0);
    t := greatest(coalesce(t, now() - interval '1 hour'), now() - interval '7 days');
    last_at := NULL;

    WHILE t + interval '1 hour' <= now() LOOP
      t := t + interval '1 hour';
      IF target IS NOT NULL THEN
        v := v + (target - v) * 0.4 + (random() * 2 - 1); -- 정한 상태 쪽으로 다가가며 조금씩 흔들림
      ELSE
        v := v - (0.35 + random() * 0.5);
      END IF;
      IF target IS NULL AND v < lo - 8 AND random() < 0.5 THEN
        INSERT INTO service.waterings (plant_id, watered_at, moisture_before, moisture_after, source)
        VALUES (d.plant_id, t, round(v), least(97, round(v + 35)), 'AUTO');
        v := least(97, v + 35);
      END IF;
      v := greatest(3, v);
      last_v := round(v);
      last_st := CASE WHEN last_v < lo THEN 'DRY' WHEN last_v > hi THEN 'WET' ELSE 'OK' END;
      last_at := t;
      INSERT INTO service.sensor_readings (device_id, plant_id, moisture_percent, status, battery_level, measured_at, received_at)
      VALUES (d.device_id, d.plant_id, last_v, last_st::service.moisture_status, greatest(d.battery_level, 20), t, t);
      added := added + 1;
    END LOOP;

    IF last_at IS NOT NULL THEN
      UPDATE service.devices SET last_seen_at = last_at, battery_level = greatest(battery_level, 20) WHERE device_id = d.device_id;
      UPDATE service.plants SET last_moisture = last_v, last_status = last_st::service.moisture_status, last_measured_at = last_at
      WHERE plant_id = d.plant_id;
    END IF;
  END LOOP;
  IF added > 0 THEN RAISE NOTICE '시드 센서 측정값 %건 추가', added; END IF;
END $$;
COMMIT;
