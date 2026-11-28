import type { ApnsEnvironment } from "./apns.ts";
import type { PostForPush } from "./payloads.ts";

export interface Device {
  apns_token: string;
  apns_environment: ApnsEnvironment;
  widget_push_token: string | null;
}

export interface PostContext {
  post: PostForPush & { thumb_path: string | null };
  coupleStatus: "pending" | "active" | "ended";
  recipientId: string;
  senderName: string;
  recipientPreview: boolean;
  recipientDevices: Device[];
}

/** Database and Storage access the functions need. Implemented with supabase-js in store.ts. */
export interface BackendStore {
  loadPostContext(postId: string): Promise<PostContext | null>;
  signThumbnail(path: string, expiresInSeconds: number): Promise<string | null>;
  displayName(userId: string): Promise<string | null>;
  devicesOf(userIds: string[]): Promise<Device[]>;
  removeDeadTokens(apnsTokens: string[], widgetTokens: string[]): Promise<void>;
  /** Deletes every Storage object below the prefix; returns the number removed. */
  removeStorageFolder(prefix: string): Promise<number>;
}
