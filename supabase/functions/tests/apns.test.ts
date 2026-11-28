import { assert, assertEquals } from "jsr:@std/assert@1";
import {
  apnsConfigFromEnv,
  apnsHost,
  apnsTopic,
  clearProviderTokenCache,
  isDeadToken,
  providerToken,
  sendApns,
} from "../_shared/apns.ts";
import { fakeApns, testConfig } from "./helpers.ts";

function decodeSegment(segment: string): Record<string, unknown> {
  const base64 = segment.replaceAll("-", "+").replaceAll("_", "/");
  return JSON.parse(atob(base64 + "=".repeat((4 - (base64.length % 4)) % 4)));
}

function segmentBytes(segment: string): Uint8Array<ArrayBuffer> {
  const base64 = segment.replaceAll("-", "+").replaceAll("_", "/");
  return Uint8Array.from(atob(base64 + "=".repeat((4 - (base64.length % 4)) % 4)), (c) => c.charCodeAt(0));
}

Deno.test("provider token is a valid ES256 JWT with kid, iss and iat", async () => {
  clearProviderTokenCache();
  const config = await testConfig();
  const token = await providerToken(config, 1_700_000_000);
  const [header, claims, signature] = token.split(".");
  assertEquals(decodeSegment(header), { alg: "ES256", kid: "ABC123DEFG" });
  assertEquals(decodeSegment(claims), { iss: "TEAM123456", iat: 1_700_000_000 });
  const valid = await crypto.subtle.verify(
    { name: "ECDSA", hash: "SHA-256" },
    config.publicKey,
    segmentBytes(signature),
    new TextEncoder().encode(`${header}.${claims}`),
  );
  assert(valid, "signature verifies with the public key");
});

Deno.test("provider token is reused for 50 minutes, then refreshed", async () => {
  clearProviderTokenCache();
  const config = await testConfig();
  const first = await providerToken(config, 1000);
  assertEquals(await providerToken(config, 1000 + 49 * 60), first);
  const refreshed = await providerToken(config, 1000 + 51 * 60);
  assert(refreshed !== first);
});

Deno.test("hosts, topics and dead-token rules", () => {
  assertEquals(apnsHost("sandbox"), "https://api.sandbox.push.apple.com");
  assertEquals(apnsHost("production"), "https://api.push.apple.com");
  assertEquals(apnsHost("production", "http://localhost:9999/"), "http://localhost:9999");
  assertEquals(apnsTopic("com.example.yakin", "alert"), "com.example.yakin");
  assertEquals(apnsTopic("com.example.yakin", "widgets"), "com.example.yakin.push-type.widgets");
  assert(isDeadToken(410, "Unregistered"));
  assert(isDeadToken(400, "BadDeviceToken"));
  assert(!isDeadToken(400, "DeviceTokenNotForTopic"));
  assert(!isDeadToken(429, "TooManyRequests"));
  assert(!isDeadToken(500));
});

Deno.test("sendApns sets the APNs headers and reports failures", async () => {
  clearProviderTokenCache();
  const config = await testConfig();
  const apns = fakeApns({ deadbeef: { status: 410, reason: "Unregistered" } });

  const ok = await sendApns(config, {
    deviceToken: "cafe",
    environment: "sandbox",
    pushType: "alert",
    payload: { aps: {} },
    collapseId: "post-1",
  }, apns.fetchImpl);
  assertEquals(ok.status, 200);
  assertEquals(ok.tokenIsDead, false);
  const request = apns.requests[0];
  assertEquals(request.url, "https://api.sandbox.push.apple.com/3/device/cafe");
  assertEquals(request.headers["apns-push-type"], "alert");
  assertEquals(request.headers["apns-topic"], "com.example.yakin");
  assertEquals(request.headers["apns-priority"], "10");
  assertEquals(request.headers["apns-collapse-id"], "post-1");
  assert(request.headers.authorization.startsWith("bearer "));

  const widget = await sendApns(config, {
    deviceToken: "deadbeef",
    environment: "production",
    pushType: "widgets",
    payload: { aps: { "content-changed": true } },
  }, apns.fetchImpl);
  assertEquals(widget, { deviceToken: "deadbeef", status: 410, reason: "Unregistered", tokenIsDead: true });
  assertEquals(apns.requests[1].headers["apns-topic"], "com.example.yakin.push-type.widgets");
  assertEquals(apns.requests[1].headers["apns-priority"], "5");
});

Deno.test("network errors are reported, not thrown", async () => {
  const config = await testConfig();
  const result = await sendApns(config, {
    deviceToken: "cafe",
    environment: "sandbox",
    pushType: "alert",
    payload: {},
  }, () => Promise.reject(new Error("offline")));
  assertEquals(result.status, 0);
  assertEquals(result.tokenIsDead, false);
});

Deno.test("config from env requires all four values and unescapes newlines", () => {
  const env: Record<string, string> = {
    APNS_KEY_ID: "K",
    APNS_TEAM_ID: "T",
    APNS_PRIVATE_KEY: "-----BEGIN PRIVATE KEY-----\\nabc\\n-----END PRIVATE KEY-----",
    APNS_BUNDLE_ID: "com.example.yakin",
  };
  const config = apnsConfigFromEnv((name) => env[name]);
  assert(config?.privateKeyPem.includes("\nabc\n"));
  delete env.APNS_TEAM_ID;
  assertEquals(apnsConfigFromEnv((name) => env[name]), null);
});
