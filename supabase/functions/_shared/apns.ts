// Token-based (.p8) APNs client. Works in the Supabase Edge Runtime (Deno), whose fetch
// negotiates HTTP/2 with APNs.
//
// Required secrets (supabase secrets set ...):
//   APNS_KEY_ID        10-character key ID of the .p8 key
//   APNS_TEAM_ID       Apple Developer team ID
//   APNS_PRIVATE_KEY   contents of AuthKey_<KEYID>.p8 (PEM, newlines kept or as \n)
//   APNS_BUNDLE_ID     the app's bundle ID, e.g. com.example.yakin
// Optional:
//   APNS_HOST_OVERRIDE base URL used instead of Apple's hosts (tests only)

export type ApnsEnvironment = "sandbox" | "production";
export type ApnsPushType = "alert" | "background" | "widgets";

export interface ApnsConfig {
  keyId: string;
  teamId: string;
  privateKeyPem: string;
  bundleId: string;
  hostOverride?: string;
}

export interface ApnsMessage {
  deviceToken: string;
  environment: ApnsEnvironment;
  pushType: ApnsPushType;
  payload: Record<string, unknown>;
  /** 10 = immediate (alerts), 5 = power-considerate (background, widgets). */
  priority?: 5 | 10;
  /** Replaces an earlier notification with the same id on the device. */
  collapseId?: string;
}

export interface ApnsResult {
  deviceToken: string;
  status: number;
  reason?: string;
  /** The token will never work again and should be deleted. */
  tokenIsDead: boolean;
}

export function apnsConfigFromEnv(get: (name: string) => string | undefined = Deno.env.get): ApnsConfig | null {
  const keyId = get("APNS_KEY_ID");
  const teamId = get("APNS_TEAM_ID");
  const privateKeyPem = get("APNS_PRIVATE_KEY");
  const bundleId = get("APNS_BUNDLE_ID");
  if (!keyId || !teamId || !privateKeyPem || !bundleId) return null;
  return { keyId, teamId, privateKeyPem: privateKeyPem.replaceAll("\\n", "\n"), bundleId, hostOverride: get("APNS_HOST_OVERRIDE") || undefined };
}

export function apnsHost(environment: ApnsEnvironment, override?: string): string {
  if (override) return override.replace(/\/$/, "");
  return environment === "sandbox" ? "https://api.sandbox.push.apple.com" : "https://api.push.apple.com";
}

/** Topic per push type. Widget pushes use a dedicated suffix (WidgetKit push docs). */
export function apnsTopic(bundleId: string, pushType: ApnsPushType): string {
  return pushType === "widgets" ? `${bundleId}.push-type.widgets` : bundleId;
}

/** Apple: 410 Unregistered, or 400 BadDeviceToken. Other errors are transient or config problems. */
export function isDeadToken(status: number, reason?: string): boolean {
  return status === 410 || reason === "Unregistered" || (status === 400 && reason === "BadDeviceToken");
}

// --- Provider token (JWT, ES256) -------------------------------------------------

function base64url(bytes: Uint8Array): string {
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replaceAll("+", "-").replaceAll("/", "_").replace(/=+$/, "");
}

function pemToPkcs8(pem: string): Uint8Array<ArrayBuffer> {
  const body = pem.replace(/-----(BEGIN|END) PRIVATE KEY-----/g, "").replace(/\s+/g, "");
  return Uint8Array.from(atob(body), (c) => c.charCodeAt(0));
}

const tokenCache = new Map<string, { token: string; issuedAt: number }>();

/**
 * Signed provider token. APNs rejects tokens older than one hour and refreshing more often
 * than every 20 minutes, so a token is reused for 50 minutes.
 */
export async function providerToken(config: ApnsConfig, nowSeconds = Math.floor(Date.now() / 1000)): Promise<string> {
  const cacheKey = `${config.teamId}.${config.keyId}`;
  const cached = tokenCache.get(cacheKey);
  if (cached && nowSeconds - cached.issuedAt < 50 * 60) return cached.token;

  const encoder = new TextEncoder();
  const header = base64url(encoder.encode(JSON.stringify({ alg: "ES256", kid: config.keyId })));
  const claims = base64url(encoder.encode(JSON.stringify({ iss: config.teamId, iat: nowSeconds })));
  const signingInput = `${header}.${claims}`;

  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemToPkcs8(config.privateKeyPem),
    { name: "ECDSA", namedCurve: "P-256" },
    false,
    ["sign"],
  );
  // WebCrypto returns the raw r||s signature, which is the JWS ES256 format.
  const signature = new Uint8Array(
    await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, key, encoder.encode(signingInput)),
  );
  const token = `${signingInput}.${base64url(signature)}`;
  tokenCache.set(cacheKey, { token, issuedAt: nowSeconds });
  return token;
}

export function clearProviderTokenCache() {
  tokenCache.clear();
}

// --- Sending ------------------------------------------------------------------------

export type Fetch = (input: string, init: RequestInit) => Promise<Response>;

export async function sendApns(config: ApnsConfig, message: ApnsMessage, fetchImpl: Fetch = fetch): Promise<ApnsResult> {
  const headers: Record<string, string> = {
    authorization: `bearer ${await providerToken(config)}`,
    "apns-push-type": message.pushType,
    "apns-topic": apnsTopic(config.bundleId, message.pushType),
    "apns-priority": String(message.priority ?? (message.pushType === "alert" ? 10 : 5)),
    "content-type": "application/json",
  };
  if (message.collapseId) headers["apns-collapse-id"] = message.collapseId.slice(0, 64);

  const url = `${apnsHost(message.environment, config.hostOverride)}/3/device/${message.deviceToken}`;
  try {
    const response = await fetchImpl(url, { method: "POST", headers, body: JSON.stringify(message.payload) });
    let reason: string | undefined;
    if (!response.ok) {
      try {
        reason = (await response.json())?.reason;
      } catch {
        reason = undefined;
      }
    } else {
      await response.body?.cancel();
    }
    return { deviceToken: message.deviceToken, status: response.status, reason, tokenIsDead: isDeadToken(response.status, reason) };
  } catch (error) {
    return { deviceToken: message.deviceToken, status: 0, reason: String(error), tokenIsDead: false };
  }
}
