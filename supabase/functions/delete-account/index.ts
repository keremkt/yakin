// Deletes the caller's account (App Store requirement, CLAUDE.md §9):
// ends or cancels the couple (shared posts and media are removed for both partners),
// removes the avatar, then deletes the auth user; profile and devices cascade.
import { bearerToken, json } from "../_shared/http.ts";
import { adminClient, SupabaseBackendStore } from "../_shared/store.ts";

Deno.serve(async (request) => {
  if (request.method !== "POST") return json({ error: "method_not_allowed" }, 405);
  const jwt = bearerToken(request);
  if (!jwt) return json({ error: "unauthorized" }, 401);

  const admin = adminClient();
  const { data: userData, error: userError } = await admin.auth.getUser(jwt);
  if (userError || !userData.user) return json({ error: "unauthorized" }, 401);
  const userId = userData.user.id;
  const store = new SupabaseBackendStore(admin);

  try {
    const { data: coupleId, error: endError } = await admin.rpc("end_couple_for_user", { p_user_id: userId });
    if (endError) throw endError;
    // The couple webhook also cleans up; doing it here keeps deletion complete if it is not configured.
    if (coupleId) await store.removeStorageFolder(`couples/${coupleId}`);
    await store.removeStorageFolder(`users/${userId}`);

    const { error: deleteError } = await admin.auth.admin.deleteUser(userId);
    if (deleteError) throw deleteError;
    return json({ deleted: true });
  } catch (error) {
    console.error("delete-account failed", error);
    return json({ error: "internal" }, 500);
  }
});
