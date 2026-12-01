-- g-log 개발용 시드 데이터 (마이그레이션이 아님. 운영 DB에서 실행하지 않는다)
--
-- 실행 (로컬 Postgres 컨테이너가 glog-postgres일 때):
--   docker cp seeds/dev-seed.sql glog-postgres:/tmp/dev-seed.sql
--   docker exec glog-postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -v ON_ERROR_STOP=1 -v confirm=dev -f /tmp/dev-seed.sql'
--
-- - confirm=dev를 붙이지 않으면 아무것도 하지 않고 끝난다.
-- - 시드 회원은 이메일이 @seed.glog.dev, 시드 센서는 번호가 GL-SEED-로 시작한다. 다시 실행하면 이전 시드만 지우고 새로 넣는다.
-- - 시드 회원의 비밀번호는 모두 glog-dev-1234 (auth 서버와 같은 scrypt 해시). 관리자는 seed-admin@seed.glog.dev
-- - 닉네임, 글, 수치는 모두 지어낸 값이다.

\if :{?confirm}
\else
  \echo 'confirm 변수가 없습니다. 개발 DB에서만 -v confirm=dev 를 붙여 실행하세요.'
  \quit
\endif
SELECT :'confirm' = 'dev' AS seed_ok \gset
\if :seed_ok
\else
  \echo 'confirm=dev 가 아닙니다. 실행하지 않습니다.'
  \quit
\endif

BEGIN;

DO $$
DECLARE
  seed_users bigint[];
  dev_hash text := '$scrypt$ln=17,r=8,p=1$qMhpB7KBeLt8hNKFPsiZtQ$LkZytcijVJ+2z7dxnsEU61Ymiijz97AsJKh8eGPH/mc';
  nicks text[] := ARRAY['새싹지기','초록손님','거실정원','물주기봇','새싹이네','침실화분','토마토밭','새싹연구소','식물집사','물조리개',
                        '몬스테라맘','허브상자','창가식물','다육이네','고무나무','바질농부','스투키집','아이비덩굴','로즈마리','산세베리아',
                        '테이블야자','선인장꽃','행운목','홍콩야자','스킨답서스','필레아','칼라데아','올리브나무','극락조','알로카시아'];
  plant_types text[] := ARRAY['몬스테라','바질','방울토마토','스투키','로즈마리','고무나무','다육이','스킨답서스','필레아','올리브나무'];
  places text[] := ARRAY['거실','베란다','주방','침실','창가','책상','욕실','선반'];
  dry_t int[] := ARRAY[45,40,50,25,30,40,20,45,40,30];
  wet_t int[] := ARRAY[75,70,80,55,60,70,45,75,70,60];
  i int; k int; h int; d int;
  uid bigint; pid bigint; did bigint; v_post bigint;
  st text; joined timestamptz; n_plants int; t int; v numeric; lo int; hi int;
  offline_h int; last_at timestamptz; last_v int; last_st text;
  admin_id bigint;
  user_ids bigint[] := '{}';
  active_ids bigint[] := '{}';
  post_titles text[] := ARRAY['바질 잎이 처져요','몬스테라 일주일 수분 기록','과습일 때 배수 확인하는 법','스투키 센서 연결 후기','겨울철 물주기 간격 조절',
                              '센서가 오프라인으로 떠요','방울토마토 첫 수확','다육이는 건조 기준을 낮게','허브 3종 한 달 기록','적정 범위는 어떻게 정하나요?',
                              '센서 꽂는 깊이','물 주고 수분이 안 올라가요','로즈마리 잎끝이 말라요','고무나무 새잎 났어요','필레아 분갈이 후기',
                              '배터리는 얼마나 가나요?','스킨답서스 수경 vs 흙','올리브나무 겨울나기','알림이 너무 자주 와요','처음 키우는 식물 추천'];
  comment_texts text[] := ARRAY['저도 같은 문제였어요. 배수 구멍을 확인해 보세요.','그래프 공유해 주셔서 고마워요!','센서 전원을 껐다 켜 보세요.',
                                '물 주고 한두 시간 뒤에 값이 올라가요.','좋은 팁이네요.','저희 집도 그래요.','적정 범위를 조금 낮춰 보세요.'];
  cats text[] := ARRAY['QUESTION','RECORD','TIP'];
BEGIN
  /* ---------- 이전 시드 지우기 ---------- */
  SELECT coalesce(array_agg(user_id), '{}') INTO seed_users FROM auth.users WHERE email LIKE '%@seed.glog.dev' OR (email IS NULL AND user_id IN (SELECT user_id FROM service.user_profiles WHERE nickname LIKE '%[시드]%'));
  DELETE FROM service.post_likes WHERE user_id = ANY(seed_users) OR post_id IN (SELECT p.post_id FROM service.posts p WHERE p.user_id = ANY(seed_users));
  DELETE FROM service.comments WHERE user_id = ANY(seed_users) OR post_id IN (SELECT p.post_id FROM service.posts p WHERE p.user_id = ANY(seed_users));
  DELETE FROM service.post_attachments WHERE post_id IN (SELECT p.post_id FROM service.posts p WHERE p.user_id = ANY(seed_users));
  DELETE FROM service.posts WHERE user_id = ANY(seed_users);
  DELETE FROM service.announcements WHERE author_id = ANY(seed_users);
  DELETE FROM service.advices WHERE user_id = ANY(seed_users);
  DELETE FROM service.notifications WHERE user_id = ANY(seed_users);
  DELETE FROM service.sensor_readings WHERE device_id IN (SELECT device_id FROM service.devices WHERE serial_number LIKE 'GL-SEED-%');
  DELETE FROM service.waterings WHERE plant_id IN (SELECT plant_id FROM service.plants WHERE user_id = ANY(seed_users));
  DELETE FROM service.device_pairing_codes WHERE user_id = ANY(seed_users);
  DELETE FROM auth.device_credentials WHERE device_id IN (SELECT device_id FROM service.devices WHERE serial_number LIKE 'GL-SEED-%');
  DELETE FROM service.devices WHERE serial_number LIKE 'GL-SEED-%';
  DELETE FROM service.plants WHERE user_id = ANY(seed_users);
  DELETE FROM auth.login_history WHERE user_id = ANY(seed_users);
  DELETE FROM auth.refresh_tokens WHERE user_id = ANY(seed_users);
  DELETE FROM auth.refresh_token_families WHERE user_id = ANY(seed_users);
  DELETE FROM auth.oauth_accounts WHERE user_id = ANY(seed_users);
  DELETE FROM auth.auth_tokens WHERE user_id = ANY(seed_users);
  DELETE FROM service.user_profiles WHERE user_id = ANY(seed_users);
  DELETE FROM auth.users WHERE user_id = ANY(seed_users);

  PERFORM setseed(0.42); -- 실행할 때마다 같은 값

  /* ---------- 관리자 ---------- */
  INSERT INTO auth.users (email, password_hash, password_changed_at, email_verified, role, status, last_login_at, created_at)
  VALUES ('seed-admin@seed.glog.dev', dev_hash, now() - interval '60 days', true, 'ADMIN', 'ACTIVE', now() - interval '1 hour', now() - interval '60 days')
  RETURNING user_id INTO admin_id;
  INSERT INTO service.user_profiles (user_id, nickname) VALUES (admin_id, '운영자[시드]');

  /* ---------- 회원 30명 (정지 2, 탈퇴 1) ---------- */
  FOR i IN 1..30 LOOP
    joined := now() - (floor(random() * 150) + 1) * interval '1 day' - floor(random() * 24) * interval '1 hour';
    IF i <= 3 THEN joined := now() - (i * 20) * interval '1 hour'; END IF; -- 이번 주 새 회원
    st := CASE WHEN i IN (5, 18) THEN 'SUSPENDED' WHEN i = 8 THEN 'WITHDRAWN' ELSE 'ACTIVE' END;
    INSERT INTO auth.users (email, password_hash, password_changed_at, email_verified, role, status, last_login_at, created_at, deleted_at)
    VALUES (
      CASE WHEN st = 'WITHDRAWN' THEN NULL ELSE 'user' || lpad(i::text, 2, '0') || '@seed.glog.dev' END,
      CASE WHEN st = 'WITHDRAWN' OR i % 3 = 0 THEN NULL ELSE dev_hash END, -- 3명 중 1명은 카카오로만 가입
      joined, st <> 'WITHDRAWN', 'USER', st::auth.user_status,
      CASE WHEN st = 'WITHDRAWN' THEN NULL ELSE greatest(joined, now() - floor(random() * 200 + 5) * interval '1 hour') END,
      joined,
      CASE WHEN st = 'WITHDRAWN' THEN now() - interval '3 days' END
    ) RETURNING user_id INTO uid;
    INSERT INTO service.user_profiles (user_id, nickname, kakao_consent, notify_dry, notify_wet, notify_offline, notify_advice)
    VALUES (uid, CASE WHEN st = 'WITHDRAWN' THEN '탈퇴한 사용자[시드]' ELSE nicks[i] || '[시드]' END,
            random() < 0.6, random() > 0.08, random() > 0.11, random() > 0.05, random() > 0.21);
    IF i % 3 = 0 AND st <> 'WITHDRAWN' THEN
      INSERT INTO auth.oauth_accounts (user_id, provider, provider_user_id) VALUES (uid, 'KAKAO', 'seed-kakao-' || i);
    END IF;
    user_ids := user_ids || uid;
    IF st = 'ACTIVE' THEN active_ids := active_ids || uid; END IF;

    /* 로그인 이력 (최근 30일) */
    IF st <> 'WITHDRAWN' THEN
      FOR k IN 1..(2 + floor(random() * 6))::int LOOP
        INSERT INTO auth.login_history (user_id, method, success, ip_address, created_at)
        VALUES (uid, CASE WHEN i % 3 = 0 THEN 'KAKAO' ELSE 'EMAIL' END::auth.login_method, true,
                '203.0.113.' || (10 + i), greatest(joined, now() - floor(random() * 30 * 24) * interval '1 hour'));
      END LOOP;
    END IF;
    IF i IN (1, 13) THEN -- 로그인 실패가 반복된 회원
      FOR k IN 1..(CASE WHEN i = 1 THEN 6 ELSE 4 END) LOOP
        INSERT INTO auth.login_history (user_id, method, success, ip_address, created_at)
        VALUES (uid, 'EMAIL', false, '198.51.100.' || (40 + k % 2), now() - (k * 3) * interval '1 minute' - interval '2 hours');
      END LOOP;
    END IF;

    /* ---------- 화분 · 센서 · 측정값 (지난 7일, 1시간마다) ---------- */
    IF st = 'WITHDRAWN' THEN CONTINUE; END IF;
    n_plants := floor(random() * 4)::int + (CASE WHEN i % 7 = 0 THEN 0 ELSE 1 END);
    FOR k IN 1..n_plants LOOP
      t := floor(random() * 10)::int + 1;
      lo := dry_t[t]; hi := wet_t[t];
      INSERT INTO service.plants (user_id, name, plant_type, place, dry_threshold, wet_threshold, created_at)
      VALUES (uid, places[floor(random() * 8)::int + 1] || ' ' || plant_types[t], plant_types[t], places[floor(random() * 8)::int + 1], lo, hi,
              least(now() - interval '1 hour', greatest(joined, now() - interval '40 days') + interval '1 day'))
      RETURNING plant_id INTO pid;

      IF random() < 0.12 THEN CONTINUE; END IF; -- 센서를 아직 연결하지 않은 화분 (수집 대기)

      INSERT INTO service.devices (serial_number, user_id, plant_id, battery_level, report_interval_sec, firmware_version, registered_at, created_at)
      VALUES ('GL-SEED-' || lpad(pid::text, 4, '0'), uid, pid, 0, 3600,
              (ARRAY['1.4.2','1.4.2','1.5.0','1.3.9'])[floor(random() * 4)::int + 1], now() - interval '8 days', now() - interval '8 days')
      RETURNING device_id INTO did;
      INSERT INTO auth.device_credentials (device_id, api_key_hash, issued_at)
      VALUES (did, encode(sha256(convert_to('seed-key-' || did, 'UTF8')), 'hex'), now() - interval '8 days');

      offline_h := CASE WHEN random() < 0.08 THEN floor(random() * 40)::int + 3 ELSE 0 END; -- 오프라인 센서
      v := lo + random() * (hi - lo);
      FOR h IN REVERSE 168..offline_h LOOP
        v := v - (0.35 + random() * 0.5);
        IF v < lo - 8 AND random() < 0.5 THEN -- 물주기 (자동 감지)
          INSERT INTO service.waterings (plant_id, watered_at, moisture_before, moisture_after, source)
          VALUES (pid, now() - h * interval '1 hour', round(v), least(97, round(v + 35)), CASE WHEN random() < 0.8 THEN 'AUTO' ELSE 'MANUAL' END::service.watering_source);
          v := least(97, v + 35);
        END IF;
        IF random() < 0.04 THEN v := least(97, v + 25); END IF; -- 가끔 과습
        v := greatest(3, v);
        last_v := round(v);
        last_st := CASE WHEN last_v < lo THEN 'DRY' WHEN last_v > hi THEN 'WET' ELSE 'OK' END;
        last_at := now() - h * interval '1 hour';
        INSERT INTO service.sensor_readings (device_id, plant_id, moisture_percent, status, battery_level, measured_at, received_at)
        VALUES (did, pid, last_v, last_st::service.moisture_status, 90 - (168 - h) / 4, last_at, last_at);
      END LOOP;
      UPDATE service.devices SET battery_level = CASE WHEN offline_h > 0 THEN floor(random() * 12)::int + 3 ELSE floor(random() * 80)::int + 20 END,
             last_seen_at = last_at WHERE device_id = did;
      UPDATE service.plants SET last_moisture = last_v, last_status = last_st::service.moisture_status, last_measured_at = last_at WHERE plant_id = pid;

      /* 알림 (지난 14일) */
      FOR d IN 0..13 LOOP
        IF random() < 0.35 THEN
          INSERT INTO service.notifications (user_id, plant_id, tone, title, body, is_read, read_at, created_at)
          VALUES (uid, pid, 'DRY', '수분이 건조 기준 아래로 내려갔어요', '흙 상태를 직접 확인해 주세요.', random() < 0.82, NULL, now() - d * interval '1 day' - floor(random() * 20) * interval '1 hour');
        END IF;
        IF random() < 0.14 THEN
          INSERT INTO service.notifications (user_id, plant_id, tone, title, body, is_read, created_at)
          VALUES (uid, pid, 'WET', '수분이 과습 기준을 넘었어요', '배수 구멍이 막히지 않았는지 확인해 주세요.', random() < 0.78, now() - d * interval '1 day' - floor(random() * 20) * interval '1 hour');
        END IF;
        IF random() < 0.18 THEN
          INSERT INTO service.notifications (user_id, plant_id, tone, title, body, is_read, created_at)
          VALUES (uid, pid, 'ADVICE', '새 조언이 도착했어요', NULL, random() < 0.64, now() - d * interval '1 day' - floor(random() * 20) * interval '1 hour');
        END IF;
        IF random() < 0.2 THEN
          INSERT INTO service.notifications (user_id, plant_id, tone, title, body, is_read, created_at)
          VALUES (uid, pid, 'OK', '수분이 적정 범위로 돌아왔어요', NULL, random() < 0.55, now() - d * interval '1 day' - floor(random() * 20) * interval '1 hour');
        END IF;
      END LOOP;
      IF offline_h > 2 THEN
        INSERT INTO service.notifications (user_id, plant_id, tone, title, body, created_at)
        VALUES (uid, pid, 'OFFLINE', '센서 신호가 끊겼어요', '센서 전원과 와이파이 연결을 확인해 주세요.', now() - (offline_h - 2) * interval '1 hour');
      END IF;

      /* 조언 */
      FOR d IN 1..(1 + floor(random() * 3))::int LOOP
        INSERT INTO service.advices (user_id, plant_id, tone, moisture, content, basis, helpful, feedback_at, created_at)
        VALUES (uid, pid, (CASE WHEN d = 1 AND offline_h > 0 THEN 'OFFLINE' WHEN d = 1 THEN last_st ELSE (ARRAY['OK','OK','DRY','WET'])[floor(random() * 4)::int + 1] END)::service.advice_tone,
                last_v,
                (ARRAY['수분이 적정 범위 아래로 내려갔어요. 오늘 안에 겉흙이 마른 정도를 확인하고 물을 주세요.',
                       '수분 변화가 완만하게 이어지고 있어요. 지금의 물주기 간격을 유지해 주세요.',
                       '수분이 높은 상태가 이틀째 이어지고 있어요. 배수 구멍이 막히지 않았는지 확인해 주세요.',
                       '최근 3일 동안 수분이 빠르게 내려가고 있어요. 물주기 간격을 하루 줄여 보세요.'])[floor(random() * 4)::int + 1],
                '최근 7일 측정값',
                CASE WHEN random() < 0.48 THEN true WHEN random() < 0.35 THEN false END,
                now() - (d * 2) * interval '1 day' + interval '3 hours',
                now() - (d * 2) * interval '1 day');
      END LOOP;
    END LOOP;
  END LOOP;

  /* ---------- 커뮤니티 글 20개 · 댓글 · 공감 ---------- */
  FOR i IN 1..20 LOOP
    uid := active_ids[floor(random() * array_length(active_ids, 1))::int + 1];
    INSERT INTO service.posts (user_id, category, title, body, is_hidden, created_at)
    VALUES (uid, cats[floor(random() * 3)::int + 1]::service.post_category, post_titles[i],
            post_titles[i] || ' 관련해서 기록을 남겨요. 비슷한 경험이 있으면 댓글로 알려 주세요.',
            i = 20, now() - (i * 11) * interval '1 hour')
    RETURNING posts.post_id INTO v_post;
    FOR k IN 1..floor(random() * 5)::int LOOP
      INSERT INTO service.comments (post_id, user_id, content, created_at)
      VALUES (v_post, active_ids[floor(random() * array_length(active_ids, 1))::int + 1], comment_texts[floor(random() * 7)::int + 1],
              now() - (i * 11) * interval '1 hour' + (k * 20) * interval '1 minute');
    END LOOP;
    INSERT INTO service.post_likes (post_id, user_id, created_at)
    SELECT v_post, a, now() - (i * 10) * interval '1 hour' FROM unnest(active_ids) a WHERE random() < 0.25 ON CONFLICT DO NOTHING;
    UPDATE service.posts SET
      like_count = (SELECT count(*) FROM service.post_likes l WHERE l.post_id = posts.post_id),
      comment_count = (SELECT count(*) FROM service.comments c WHERE c.post_id = posts.post_id AND c.deleted_at IS NULL)
    WHERE posts.post_id = v_post;
  END LOOP;

  /* ---------- 공지사항 (게시 3, 임시 저장 1) ---------- */
  INSERT INTO service.announcements (title, body, status, published_at, author_id, created_at, updated_at) VALUES
    ('[시드] 12월 정기 서버 점검 안내', '점검하는 동안에는 센서 값을 받지 못하고, 점검이 끝나면 센서가 그동안 모아 둔 값을 다시 보내요.', 'PUBLISHED', now() - interval '3 hours', admin_id, now() - interval '3 hours', now() - interval '3 hours'),
    ('[시드] 카카오톡 알림 문구가 바뀌어요', '12월부터 건조·과습 알림에 현재 수분과 적정 범위를 함께 보내요.', 'PUBLISHED', now() - interval '4 days', admin_id, now() - interval '4 days', now() - interval '4 days'),
    ('[시드] 커뮤니티 이용 규칙 안내', '광고 글, 같은 내용을 반복한 글은 예고 없이 숨겨질 수 있어요.', 'PUBLISHED', now() - interval '16 days', admin_id, now() - interval '16 days', now() - interval '16 days'),
    ('[시드] 겨울철 센서 배터리 관리 안내', '기온이 낮으면 배터리가 빨리 닳을 수 있어요.', 'DRAFT', NULL, admin_id, now() - interval '50 minutes', now() - interval '50 minutes');

  RAISE NOTICE '시드 완료: 회원 %명(관리자 포함), 화분 %개, 센서 %대, 측정값 %건, 글 %개',
    array_length(user_ids, 1) + 1,
    (SELECT count(*) FROM service.plants WHERE user_id = ANY(user_ids)),
    (SELECT count(*) FROM service.devices WHERE serial_number LIKE 'GL-SEED-%'),
    (SELECT count(*) FROM service.sensor_readings r JOIN service.devices dv ON dv.device_id = r.device_id WHERE dv.serial_number LIKE 'GL-SEED-%'),
    (SELECT count(*) FROM service.posts WHERE user_id = ANY(user_ids));
END $$;

COMMIT;
