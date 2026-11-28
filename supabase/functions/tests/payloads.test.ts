import { assert, assertEquals } from "jsr:@std/assert@1";
import {
  coupleEndedPayload,
  MAX_PAYLOAD_BYTES,
  partnerJoinedPayload,
  payloadSize,
  type PostForPush,
  postAlertPayload,
  widgetReloadPayload,
} from "../_shared/payloads.ts";
import { sampleNote, samplePhoto } from "./helpers.ts";

// Shared with YakinKit's Swift tests: the extension must decode exactly what the server sends.
const fixtures = new URL("../../../YakinKit/Tests/YakinKitTests/Fixtures/", import.meta.url);

async function fixture(name: string): Promise<unknown> {
  return JSON.parse(await Deno.readTextFile(new URL(name, fixtures)));
}

Deno.test("photo payload matches the shared fixture", async () => {
  const payload = postAlertPayload({
    post: samplePhoto,
    senderName: "Elif",
    preview: true,
    thumbnailURL: "https://example.supabase.co/storage/v1/object/sign/media/couples/x/thumb.jpg?token=abc",
  });
  assertEquals(payload, await fixture("push_post_photo.json"));
});

Deno.test("note payload matches the shared fixture", async () => {
  const payload = postAlertPayload({ post: sampleNote, senderName: "Elif", preview: true, thumbnailURL: null });
  assertEquals(payload, await fixture("push_post_note.json"));
});

Deno.test("partner joined and couple ended payloads match the shared fixtures", async () => {
  assertEquals(
    partnerJoinedPayload({ coupleId: samplePhoto.couple_id, partnerId: samplePhoto.sender_id, partnerName: "Elif" }),
    await fixture("push_partner_joined.json"),
  );
  assertEquals(coupleEndedPayload(samplePhoto.couple_id), await fixture("push_couple_ended.json"));
});

Deno.test("alert text per kind and preference", () => {
  const alert = (post: PostForPush, preview = true) =>
    (postAlertPayload({ post, senderName: "Elif", preview, thumbnailURL: null }).aps as Record<string, unknown>).alert;

  assertEquals(alert(samplePhoto), { title: "Elif", "loc-key": "push.post.photoWithCaption", "loc-args": ["kahve molası ☕️"] });
  assertEquals(alert({ ...samplePhoto, caption: null }), { title: "Elif", "loc-key": "push.post.photo" });
  assertEquals(alert({ ...samplePhoto, kind: "doodle", caption: null }), { title: "Elif", "loc-key": "push.post.doodle" });
  assertEquals(alert(sampleNote), { title: "Elif", body: "Akşam ararım 🌙" });
  // Preview off: no content on the lock screen.
  assertEquals(alert(sampleNote, false), { title: "Elif", "loc-key": "push.post.generic" });
  assertEquals(alert({ ...samplePhoto, is_surprise: true }), { title: "Elif", "loc-key": "push.post.surprise" });
});

Deno.test("worst-case note stays under the APNs size limit", () => {
  const longNote = { ...sampleNote, caption: "🌙".repeat(280) };
  const payload = postAlertPayload({
    post: longNote,
    senderName: "x".repeat(40),
    preview: true,
    thumbnailURL: "https://example.supabase.co/" + "a".repeat(600),
  });
  assert(payloadSize(payload) < MAX_PAYLOAD_BYTES, `payload is ${payloadSize(payload)} bytes`);
});

Deno.test("widget reload payload follows the WidgetKit push format", () => {
  assertEquals(widgetReloadPayload(), { aps: { "content-changed": true } });
});
