// APNs payloads. Notification texts are localization keys resolved on the device from the
// app's Localizable.xcstrings (CLAUDE.md rule 7), so the server needs no locale.
//
// The `yakin` dictionary is read by the notification service extension to update the widget
// without network access or a session. Keep it in sync with YakinKit's PushPayload.swift;
// tests/payloads.test.ts compares against the shared fixtures.

export const PAYLOAD_VERSION = 1;
/** APNs limit for alert notifications. */
export const MAX_PAYLOAD_BYTES = 4096;

export type PostKind = "photo" | "note" | "doodle";

export interface PostForPush {
  id: string;
  couple_id: string;
  sender_id: string;
  kind: PostKind;
  caption: string | null;
  note_style: string | null;
  is_surprise: boolean;
  created_at: string;
}

export interface PostAlertInput {
  post: PostForPush;
  senderName: string;
  /** Recipient's preference: show photo / note text on the lock screen. */
  preview: boolean;
  /** Short-lived signed URL of the widget thumbnail (photos and doodles). */
  thumbnailURL: string | null;
}

function alertFor(input: PostAlertInput): Record<string, unknown> {
  const { post, senderName, preview } = input;
  const title = senderName;
  if (post.is_surprise) return { title, "loc-key": "push.post.surprise" };
  if (!preview) return { title, "loc-key": "push.post.generic" };
  switch (post.kind) {
    case "note":
      return { title, body: post.caption ?? "" };
    case "doodle":
      return { title, "loc-key": "push.post.doodle" };
    case "photo":
      return post.caption
        ? { title, "loc-key": "push.post.photoWithCaption", "loc-args": [post.caption] }
        : { title, "loc-key": "push.post.photo" };
  }
}

export function postAlertPayload(input: PostAlertInput): Record<string, unknown> {
  const { post } = input;
  return {
    aps: {
      alert: alertFor(input),
      sound: "default",
      "mutable-content": 1,
      "thread-id": `couple-${post.couple_id}`,
    },
    yakin: {
      v: PAYLOAD_VERSION,
      type: "post",
      post: {
        id: post.id,
        sender_id: post.sender_id,
        kind: post.kind,
        caption: post.caption,
        note_style: post.note_style,
        is_surprise: post.is_surprise,
        created_at: post.created_at,
      },
      sender_name: input.senderName,
      thumb_url: input.thumbnailURL,
      preview: input.preview,
    },
  };
}

export function partnerJoinedPayload(input: { coupleId: string; partnerId: string; partnerName: string }) {
  return {
    aps: {
      alert: { "loc-key": "push.partnerJoined", "loc-args": [input.partnerName] },
      sound: "default",
      "mutable-content": 1,
    },
    yakin: {
      v: PAYLOAD_VERSION,
      type: "partner_joined",
      couple_id: input.coupleId,
      partner: { id: input.partnerId, name: input.partnerName },
    },
  };
}

/** Silent push: the app clears widget data when the couple ended on the other phone. */
export function coupleEndedPayload(coupleId: string) {
  return {
    aps: { "content-available": 1 },
    yakin: { v: PAYLOAD_VERSION, type: "couple_ended", couple_id: coupleId },
  };
}

/** WidgetKit push: asks the system to reload the app's widgets (iOS 26+). */
export function widgetReloadPayload() {
  return { aps: { "content-changed": true } };
}

export function payloadSize(payload: unknown): number {
  return new TextEncoder().encode(JSON.stringify(payload)).length;
}
