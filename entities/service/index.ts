import { Advice } from './advice.entity.js';
import { Announcement } from './announcement.entity.js';
import { Comment } from './comment.entity.js';
import { DevicePairingCode } from './device-pairing-code.entity.js';
import { Device } from './device.entity.js';
import { Notification } from './notification.entity.js';
import { Plant } from './plant.entity.js';
import { PostAttachment } from './post-attachment.entity.js';
import { PostLike } from './post-like.entity.js';
import { Post } from './post.entity.js';
import { SensorReading } from './sensor-reading.entity.js';
import { UserProfile } from './user-profile.entity.js';
import { Watering } from './watering.entity.js';

export {
  Advice,
  Announcement,
  Comment,
  Device,
  DevicePairingCode,
  Notification,
  Plant,
  Post,
  PostAttachment,
  PostLike,
  SensorReading,
  UserProfile,
  Watering,
};

/** service 스키마 엔티티 */
export const SERVICE_ENTITIES = [
  UserProfile,
  Plant,
  Device,
  DevicePairingCode,
  SensorReading,
  Watering,
  Notification,
  Advice,
  Post,
  PostAttachment,
  PostLike,
  Comment,
  Announcement,
];
