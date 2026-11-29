import { assert, assertEquals } from "jsr:@std/assert@1";
import { handleCoupleEvent, handlePostCreated, parseCoupleEvent, THUMBNAIL_URL_TTL_SECONDS } from "../_shared/handlers.ts";
import { isAuthorizedWebhook } from "../_shared/http.ts";
import { fakeApns, FakeStore, sampleNote, samplePhoto, testConfig } from "./helpers.ts";

const RECIPIENT = "40000000-0000-0000-0000-000000000004";

function storeWithPost(post = samplePhoto) {
  const store = new FakeStore();
  store.postContext = {
    post: { ...post, thumb_path: post.kind === "note" ? null : `couples/${post.couple_id}/posts/${post.id}/thumb.jpg` },
    coupleStatus: "active",
    recipientId: RECIPIENT,
    senderName: "Elif",
    recipientPreview: true,
    recipientDevices: [
      { apns_token: "aa11", apns_environment: "production", widget_push_token: "ww11" },
      { apns_token: "bb22", apns_environment: "sandbox", widget_push_token: null },
    ],
  };
  return store;
}

Deno.test("new photo: alert to every recipient device, widget push where registered", async () => {
  const store = storeWithPost();
  const apns = fakeApns();
  const result = await handlePostCreated({ store, apns: await testConfig(), fetchImpl: apns.fetchImpl }, samplePhoto.id);

  assertEquals(result, { status: "done", push: { sent: 2, failed: 0, widgetPushes: 1, removedTokens: 0 } });
  assertEquals(store.signed, [`couples/${samplePhoto.couple_id}/posts/${samplePhoto.id}/thumb.jpg@${THUMBNAIL_URL_TTL_SECONDS}`]);

  // Requests run in parallel, so compare without relying on order.
  const alerts = apns.requests
    .filter((r) => r.headers["apns-push-type"] === "alert")
    .sort((a, b) => a.url.localeCompare(b.url));
  assertEquals(alerts.map((r) => r.url), [
    "https://api.push.apple.com/3/device/aa11",
    "https://api.sandbox.push.apple.com/3/device/bb22",
  ]);
  assertEquals(alerts[0].headers["apns-collapse-id"], samplePhoto.id);
  const yakin = alerts[0].body.yakin as Record<string, unknown>;
  assert(String(yakin.thumb_url).startsWith("https://storage.test/sign/"));

  const widgets = apns.requests.filter((r) => r.headers["apns-push-type"] === "widgets");
  assertEquals(widgets.map((r) => r.url), ["https://api.push.apple.com/3/device/ww11"]);
});

Deno.test("notes are not signed and carry their text", async () => {
  const store = storeWithPost(sampleNote);
  const apns = fakeApns();
  await handlePostCreated({ store, apns: await testConfig(), fetchImpl: apns.fetchImpl }, sampleNote.id);
  assertEquals(store.signed, []);
  assertEquals((apns.requests[0].body.yakin as Record<string, unknown>).thumb_url, null);
});

Deno.test("dead tokens are removed", async () => {
  const store = storeWithPost();
  const apns = fakeApns({ aa11: { status: 410, reason: "Unregistered" }, ww11: { status: 400, reason: "BadDeviceToken" } });
  const result = await handlePostCreated({ store, apns: await testConfig(), fetchImpl: apns.fetchImpl }, samplePhoto.id);
  assertEquals(store.removedApns, ["aa11"]);
  assertEquals(store.removedWidget, ["ww11"]);
  assertEquals(result.status === "done" && result.push?.removedTokens, 2);
});

Deno.test("skips: unknown post, inactive couple, no APNs config, no devices", async () => {
  const config = await testConfig();
  assertEquals(await handlePostCreated({ store: new FakeStore(), apns: config }, "x"), { status: "skipped", reason: "post_not_found" });

  const ended = storeWithPost();
  ended.postContext!.coupleStatus = "ended";
  assertEquals(await handlePostCreated({ store: ended, apns: config }, "x"), { status: "skipped", reason: "couple_not_active" });

  assertEquals(await handlePostCreated({ store: storeWithPost(), apns: null }, "x"), { status: "skipped", reason: "apns_not_configured" });

  const noDevices = storeWithPost();
  noDevices.postContext!.recipientDevices = [];
  assertEquals(await handlePostCreated({ store: noDevices, apns: config }, "x"), { status: "skipped", reason: "no_devices" });
});

Deno.test("partner joined notifies only the inviter, with the joiner's name", async () => {
  const store = new FakeStore();
  store.names = { joiner: "Burak" };
  store.devices = { inviter: [{ apns_token: "ii11", apns_environment: "sandbox", widget_push_token: null }], joiner: [{ apns_token: "jj22", apns_environment: "sandbox", widget_push_token: null }] };
  const apns = fakeApns();
  await handleCoupleEvent({ store, apns: await testConfig(), fetchImpl: apns.fetchImpl }, { event: "partner_joined", couple_id: "c1", user_ids: ["inviter", "joiner"] });
  assertEquals(apns.requests.map((r) => r.url), ["https://api.sandbox.push.apple.com/3/device/ii11"]);
  const alert = (apns.requests[0].body.aps as Record<string, unknown>).alert;
  assertEquals(alert, { "loc-key": "push.partnerJoined", "loc-args": ["Burak"] });
});

Deno.test("couple ended: media removed, silent push to both partners", async () => {
  const store = new FakeStore();
  store.devices = { a: [{ apns_token: "aa11", apns_environment: "sandbox", widget_push_token: "ww" }], b: [{ apns_token: "bb22", apns_environment: "production", widget_push_token: null }] };
  const apns = fakeApns();
  const result = await handleCoupleEvent({ store, apns: await testConfig(), fetchImpl: apns.fetchImpl }, { event: "ended", couple_id: "c1", user_ids: ["a", "b"] });
  assertEquals(store.removedFolders, ["couples/c1"]);
  const background = apns.requests.filter((r) => r.headers["apns-push-type"] === "background");
  assertEquals(background.length, 2);
  assertEquals(background[0].headers["apns-priority"], "5");
  assertEquals((background[0].body.yakin as Record<string, unknown>).type, "couple_ended");
  assertEquals(apns.requests.filter((r) => r.headers["apns-push-type"] === "widgets").length, 1);
  assertEquals(result.status === "done" && result.removedFiles, 2);
});

Deno.test("couple ended without APNs still removes media", async () => {
  const store = new FakeStore();
  const result = await handleCoupleEvent({ store, apns: null }, { event: "ended", couple_id: "c9", user_ids: ["a"] });
  assertEquals(store.removedFolders, ["couples/c9"]);
  assertEquals(result, { status: "done", removedFiles: 2 });
});

Deno.test("couple event parsing rejects malformed bodies", () => {
  assertEquals(parseCoupleEvent({ event: "ended", couple_id: "c", user_ids: ["a", null, "b"] }), { event: "ended", couple_id: "c", user_ids: ["a", "b"] });
  assertEquals(parseCoupleEvent({ event: "deleted", couple_id: "c", user_ids: [] }), null);
  assertEquals(parseCoupleEvent({ event: "ended", user_ids: [] }), null);
  assertEquals(parseCoupleEvent(null), null);
});

Deno.test("webhook secret check", () => {
  const request = (secret?: string) => new Request("http://x", { headers: secret ? { "x-webhook-secret": secret } : {} });
  assert(isAuthorizedWebhook(request("s3cret"), "s3cret"));
  assert(!isAuthorizedWebhook(request("s3cre"), "s3cret"));
  assert(!isAuthorizedWebhook(request(), "s3cret"));
  assert(!isAuthorizedWebhook(request("s3cret"), undefined));
});
