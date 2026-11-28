// Database webhook: a couple became active (partner joined) or ended.
import { apnsConfigFromEnv } from "../_shared/apns.ts";
import { handleCoupleEvent, parseCoupleEvent } from "../_shared/handlers.ts";
import { isAuthorizedWebhook, json } from "../_shared/http.ts";
import { adminClient, SupabaseBackendStore } from "../_shared/store.ts";

Deno.serve(async (request) => {
  if (request.method !== "POST") return json({ error: "method_not_allowed" }, 405);
  if (!isAuthorizedWebhook(request, Deno.env.get("WEBHOOK_SECRET"))) return json({ error: "unauthorized" }, 401);

  const event = parseCoupleEvent(await request.json().catch(() => null));
  if (!event) return json({ error: "invalid_event" }, 400);

  try {
    const result = await handleCoupleEvent(
      { store: new SupabaseBackendStore(adminClient()), apns: apnsConfigFromEnv() },
      event,
    );
    return json(result);
  } catch (error) {
    console.error("on-couple-updated failed", error);
    return json({ error: "internal" }, 500);
  }
});
