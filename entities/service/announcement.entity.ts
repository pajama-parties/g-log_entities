import {
  Column,
  CreateDateColumn,
  DeleteDateColumn,
  Entity,
  Index,
  JoinColumn,
  ManyToOne,
  PrimaryGeneratedColumn,
  UpdateDateColumn,
  type Relation,
} from 'typeorm';
import { ANNOUNCEMENT_STATUSES, type AnnouncementStatus } from '../../enums.js';
import { UserProfile } from './user-profile.entity.js';

/**
 * service.announcements — 운영자가 올리는 서비스 공지 (서비스 화면 위쪽 줄의 공지사항 창).
 * 어드민에서 쓰고 고치며, 게시(PUBLISHED)한 공지만 회원에게 보임. 삭제는 소프트 삭제.
 */
@Entity({ schema: 'service', name: 'announcements' })
@Index('idx_announcements_status_published', ['status', 'publishedAt'])
export class Announcement {
  @PrimaryGeneratedColumn({ name: 'announcement_id', type: 'bigint' })
  id: number;

  @Column({ type: 'varchar', length: 60 })
  title: string;

  @Column({ type: 'varchar', length: 500 })
  body: string;

  @Column({ type: 'enum', enum: ANNOUNCEMENT_STATUSES, enumName: 'announcement_status', default: 'DRAFT' })
  status: AnnouncementStatus;

  /** 처음 게시한 시각. 임시 저장 상태면 NULL */
  @Column({ name: 'published_at', type: 'timestamptz', nullable: true })
  publishedAt: Date | null;

  /** 쓴 관리자. 관리자 계정이 탈퇴하면 NULL */
  @Column({ name: 'author_id', type: 'bigint', nullable: true })
  authorId: number | null;

  @ManyToOne(() => UserProfile, { onDelete: 'SET NULL', nullable: true })
  @JoinColumn({ name: 'author_id' })
  author: Relation<UserProfile> | null;

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;

  @UpdateDateColumn({ name: 'updated_at', type: 'timestamptz' })
  updatedAt: Date;

  @DeleteDateColumn({ name: 'deleted_at', type: 'timestamptz', nullable: true })
  deletedAt: Date | null;
}
