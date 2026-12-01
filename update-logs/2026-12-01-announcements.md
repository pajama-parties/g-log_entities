# 공지사항 테이블(service.announcements) 추가

- **작성일**: 2026-12-01
- **작성 프로젝트**: g-log_admin
- **대상 프로젝트**: g-log_admin, g-log_service

## 변경 내용

운영자가 올리는 서비스 공지를 저장하는 `service.announcements` 테이블과 `service.announcement_status` enum(`DRAFT`, `PUBLISHED`)을 추가했다. 엔티티는 `entities/service/announcement.entity.ts`의 `Announcement`이고, `SERVICE_ENTITIES`에 등록했다.

| 컬럼 | 타입 | 설명 |
|---|---|---|
| `announcement_id` | bigint | 기본 키 |
| `title` | varchar(60) | 제목 |
| `body` | varchar(500) | 내용 |
| `status` | `announcement_status` | `DRAFT`(임시 저장) 또는 `PUBLISHED`(게시). 기본값 `DRAFT` |
| `published_at` | timestamptz, NULL 허용 | 처음 게시한 시각 |
| `author_id` | bigint, NULL 허용 | 쓴 관리자. `service.user_profiles.user_id`를 참조하고, 관리자가 탈퇴하면 NULL이 됨 |
| `created_at`, `updated_at`, `deleted_at` | timestamptz | 삭제는 소프트 삭제 |

## 필요한 작업

- g-log_admin: 어드민 API에서 공지를 쓰고 고치고 게시한다.
- g-log_service: 서비스 API에 공지 조회 경로(`GET /api/announcements`)를 만들어 `status = 'PUBLISHED'`이고 삭제되지 않은 공지를 최신순으로 내려 준다. 서비스 WEB은 지금 이 경로를 예시 데이터로 대신하고 있다.
