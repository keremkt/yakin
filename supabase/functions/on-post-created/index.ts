// Database webhook: a post was inserted. Notifies the partner's devices (visible notification
// that the notification service extension enriches) and reloads their widgets (iOS 26+).
import { apnsConfigFromEnv } from "../_shared/apns.ts";
import { handlePostCreated } from "../_shared/handlers.ts";
import { isAuthorizedWebhook, json } from "../_shared/http.ts";
import { adminClient, SupabaseBackendStore } from "../_shared/store.ts";

Deno.serve(async (request) => {
  if (request.method !== "POST") return json({ error: "method_not_allowed" }, 405);
  if (!isAuthorizedWebhook(request, Deno.env.get("WEBHOOK_SECRET"))) return json({ error: "unauthorized" }, 401);

  const body = await request.json().catch(() => null);
  const postId = body?.post_id;
  if (typeof postId !== "string") return json({ error: "post_id_required" }, 400);

  try {
    const result = await handlePostCreated(
      { store: new SupabaseBackendStore(adminClient()), apns: apnsConfigFromEnv() },
      postId,
    );
    return json(result);
  } catch (error) {
    console.error("on-post-created failed", error);
    return json({ error: "internal" }, 500);
  }
});
