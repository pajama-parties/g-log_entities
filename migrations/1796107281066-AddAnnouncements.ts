import { MigrationInterface, QueryRunner } from "typeorm";

export class AddAnnouncements1796107281066 implements MigrationInterface {
    name = 'AddAnnouncements1796107281066'

    public async up(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`
            CREATE TYPE "service"."announcement_status" AS ENUM('DRAFT', 'PUBLISHED')
        `);
        await queryRunner.query(`
            CREATE TABLE "service"."announcements" (
                "announcement_id" BIGSERIAL NOT NULL,
                "title" character varying(60) NOT NULL,
                "body" character varying(500) NOT NULL,
                "status" "service"."announcement_status" NOT NULL DEFAULT 'DRAFT',
                "published_at" TIMESTAMP WITH TIME ZONE,
                "author_id" bigint,
                "created_at" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(),
                "updated_at" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(),
                "deleted_at" TIMESTAMP WITH TIME ZONE,
                CONSTRAINT "PK_e6a88fded26412583072e5f745f" PRIMARY KEY ("announcement_id")
            )
        `);
        await queryRunner.query(`
            CREATE INDEX "idx_announcements_status_published" ON "service"."announcements" ("status", "published_at")
        `);
        await queryRunner.query(`
            ALTER TABLE "service"."announcements"
            ADD CONSTRAINT "FK_0a13cf0aa1f1a2666699ff473f0" FOREIGN KEY ("author_id") REFERENCES "service"."user_profiles"("user_id") ON DELETE
            SET NULL ON UPDATE NO ACTION
        `);
    }

    public async down(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`
            ALTER TABLE "service"."announcements" DROP CONSTRAINT "FK_0a13cf0aa1f1a2666699ff473f0"
        `);
        await queryRunner.query(`
            DROP INDEX "service"."idx_announcements_status_published"
        `);
        await queryRunner.query(`
            DROP TABLE "service"."announcements"
        `);
        await queryRunner.query(`
            DROP TYPE "service"."announcement_status"
        `);
    }

}
