import type { BackendStore, Device, PostContext } from "../_shared/types.ts";
import type { ApnsConfig } from "../_shared/apns.ts";
import type { PostForPush } from "../_shared/payloads.ts";

export const samplePhoto: PostForPush = {
  id: "10000000-0000-0000-0000-000000000001",
  couple_id: "20000000-0000-0000-0000-000000000002",
  sender_id: "30000000-0000-0000-0000-000000000003",
  kind: "photo",
  caption: "kahve molası ☕️",
  note_style: null,
  is_surprise: false,
  created_at: "2026-11-28T21:15:30.123456+00:00",
};

export const sampleNote: PostForPush = {
  ...samplePhoto,
  id: "10000000-0000-0000-0000-000000000004",
  kind: "note",
  caption: "Akşam ararım 🌙",
  note_style: "sage",
};

export async function makeTestKey(): Promise<{ pem: string; publicKey: CryptoKey }> {
  const pair = await crypto.subtle.generateKey({ name: "ECDSA", namedCurve: "P-256" }, true, ["sign", "verify"]);
  const pkcs8 = new Uint8Array(await crypto.subtle.exportKey("pkcs8", pair.privateKey));
  const base64 = btoa(String.fromCharCode(...pkcs8)).match(/.{1,64}/g)!.join("\n");
  return { pem: `-----BEGIN PRIVATE KEY-----\n${base64}\n-----END PRIVATE KEY-----\n`, publicKey: pair.publicKey };
}

export async function testConfig(): Promise<ApnsConfig & { publicKey: CryptoKey }> {
  const { pem, publicKey } = await makeTestKey();
  return { keyId: "ABC123DEFG", teamId: "TEAM123456", privateKeyPem: pem, bundleId: "com.example.yakin", publicKey };
}

export interface RecordedRequest {
  url: string;
  headers: Record<string, string>;
  body: Record<string, unknown>;
}

/** Fake APNs: answers per device token, records every request. */
export function fakeApns(responses: Record<string, { status: number; reason?: string }> = {}) {
  const requests: RecordedRequest[] = [];
  const fetchImpl = (url: string, init: RequestInit) => {
    requests.push({ url, headers: init.headers as Record<string, string>, body: JSON.parse(init.body as string) });
    const token = url.split("/").pop()!;
    const answer = responses[token] ?? { status: 200 };
    const body = answer.reason ? JSON.stringify({ reason: answer.reason }) : "";
    return Promise.resolve(new Response(body || null, { status: answer.status }));
  };
  return { requests, fetchImpl };
}

export class FakeStore implements BackendStore {
  postContext: PostContext | null = null;
  names: Record<string, string> = {};
  devices: Record<string, Device[]> = {};
  signed: string[] = [];
  removedApns: string[] = [];
  removedWidget: string[] = [];
  removedFolders: string[] = [];

  loadPostContext() {
    return Promise.resolve(this.postContext);
  }
  signThumbnail(path: string, ttl: number) {
    this.signed.push(`${path}@${ttl}`);
    return Promise.resolve(`https://storage.test/sign/${path}?token=abc`);
  }
  displayName(userId: string) {
    return Promise.resolve(this.names[userId] ?? null);
  }
  devicesOf(userIds: string[]) {
    return Promise.resolve(userIds.flatMap((id) => this.devices[id] ?? []));
  }
  removeDeadTokens(apns: string[], widget: string[]) {
    this.removedApns.push(...apns);
    this.removedWidget.push(...widget);
    return Promise.resolve();
  }
  removeStorageFolder(prefix: string) {
    this.removedFolders.push(prefix);
    return Promise.resolve(2);
  }
}
