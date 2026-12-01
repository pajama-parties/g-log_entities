# g-log DB schema

**TypeORM 엔티티, 코드값, 마이그레이션**을 담은 저장소로, g-log 백엔드가 씁니다. 백엔드 레포(auth 서버 `g-log_auth`, 서비스 API `g-log_web_API`)에 git 서브모듈로 들어갑니다 (`src/database/schema`).

```
entities/auth/      auth 스키마    (users, oauth_accounts, refresh_token_families, refresh_tokens, auth_tokens, device_credentials, login_history)
entities/service/   service 스키마 (user_profiles, plants, devices, ..., comments, announcements)
entities/index.ts   ENTITIES: 두 스키마의 엔티티 전체 (DataSource에 이 목록을 등록)
enums.ts            DB에 저장하는 코드값 (OK/DRY/WET 등)
migrations/         마이그레이션 (두 스키마 공통)
update-logs/        다른 프로젝트에 영향을 주는 변경 기록
seeds/              개발 DB용 시드 데이터 (마이그레이션이 아님)
```

- PostgreSQL DB 하나를 `auth`·`service` 스키마로 나눠 씁니다. 엔티티마다 `@Entity({ schema, name })`으로 스키마를 지정합니다.
- 두 스키마 사이에도 실제 FK가 있습니다: `service.user_profiles.user_id` → `auth.users`, `auth.device_credentials.device_id` → `service.devices`. 관계를 해석하려면 두 스키마의 엔티티가 한 DataSource에 함께 있어야 하므로 `ENTITIES`를 등록하세요.
- `typeorm` 1.x와 `pg`가 필요합니다 (가져다 쓰는 프로젝트의 node_modules에 설치된 것을 사용합니다). ESM이라 상대 import는 `.js`로 끝납니다.
- BIGINT id를 number로 받으려면 DataSource 옵션에 `parseInt8: true`를 넣으세요. 넣지 않으면 문자열로 옵니다.
- 테이블은 `synchronize`가 아니라 마이그레이션으로만 바꿉니다. 엔티티를 고치면 같은 커밋에 마이그레이션도 넣으세요.
- 여러 테이블이 함께 쓰는 enum 타입(`service.moisture_status`)은 마이그레이션 생성기가 중복으로 만들 수 있습니다. 생성된 SQL에서 `CREATE TYPE`·`DROP TYPE`이 두 번 나오지 않는지 확인하세요.

## 백엔드에서 스키마를 변경하는 절차

마이그레이션 생성·실행은 auth 서버(`g-log_auth`)에서 합니다.

```bash
cd src/database/schema
git checkout main && git pull        # 서브모듈은 처음엔 특정 커밋에 고정(detached)돼 있음
# 엔티티 수정 → g-log_auth 폴더에서 npm run migration:generate -- src/database/schema/migrations/AddSomething 실행 (이후 명령은 다시 src/database/schema에서 실행)
git add . && git commit -m "..." && git push
cd ../../..                           # 레포 루트
git add src/database/schema           # 백엔드가 새 커밋을 가리키도록
git commit -m "chore: schema 서브모듈 업데이트"
```

## 개발용 시드 데이터

`seeds/dev-seed.sql`은 개발 DB에 화면을 확인할 만한 데이터를 넣는 SQL이다. 마이그레이션과 달리 배포할 때 실행되지 않으므로 운영 DB에는 들어가지 않으며, 운영 DB에서도 직접 실행하지 않는다. 시드는 테이블이 있어야 들어가므로, 먼저 마이그레이션을 실행해 둔다.

```bash
# 로컬 Postgres 컨테이너 이름이 glog-postgres일 때 (docker ps로 확인), 이 저장소의 루트 폴더(백엔드 레포에서는 src/database/schema)에서
docker cp seeds/dev-seed.sql glog-postgres:/tmp/dev-seed.sql
docker exec glog-postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -v ON_ERROR_STOP=1 -v confirm=dev -f /tmp/dev-seed.sql'
```

- 다른 DB에서 실수로 실행하는 것을 막기 위해, `-v confirm=dev`를 붙이지 않으면 아무것도 넣지 않고 끝나게 했다.
- 회원 30명과 관리자 1명, 화분과 센서, 지난 7일의 시간별 측정값, 물주기, 지난 14일의 알림(`service.notifications`), 조언(`service.advices`), 커뮤니티 글 20개와 댓글·공감, 로그인 이력, 공지 4개를 넣는다. 날짜는 실행한 시점을 기준으로 만들므로, 다시 실행하면 그 시점의 최근 데이터가 된다. 회원 중 2명은 정지, 1명은 탈퇴 상태이고, 일부 센서는 오프라인이다.
- 시드 회원의 이메일은 `@seed.glog.dev`로 끝나고, 닉네임 끝에 `[시드]`가 붙는다. 센서 번호는 `GL-SEED-`로 시작한다. 다시 실행하면 이메일이나 닉네임 표시로 시드 회원을 찾아, 그 회원의 화분·측정값·알림·조언·글·댓글·공감·공지와 `GL-SEED-` 센서를 함께 지운 뒤 새로 넣는다. 시드가 아닌 데이터는 그대로 남는다.
- 비밀번호로 가입한 시드 회원의 비밀번호는 모두 `glog-dev-1234`다. 관리자는 `seed-admin@seed.glog.dev`, 일반 회원은 `user01@seed.glog.dev`부터 `user30@seed.glog.dev`까지다. `user03`, `user06`처럼 이메일의 번호가 3의 배수인 회원은 카카오로만 가입해서 비밀번호가 없으므로 비밀번호로는 로그인할 수 없다. `user05`와 `user18`은 정지 상태라 로그인이 막히고, `user08`은 탈퇴해서 이메일이 없다.
- 닉네임, 글, 수치는 모두 지어낸 값이다.
