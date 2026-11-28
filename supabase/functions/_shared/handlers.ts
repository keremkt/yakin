// Function logic with injected dependencies, so tests can run it without Supabase or APNs.
import type { ApnsConfig, Fetch } from "./apns.ts";
import { dispatchToDevices, type DispatchSummary } from "./dispatch.ts";
import { coupleEndedPayload, partnerJoinedPayload, postAlertPayload } from "./payloads.ts";
import type { BackendStore } from "./types.ts";

/** Signed thumbnail URLs are short-lived (CLAUDE.md §9); the extension downloads within seconds. */
export const THUMBNAIL_URL_TTL_SECONDS = 15 * 60;

export interface Deps {
  store: BackendStore;
  apns: ApnsConfig | null;
  fetchImpl?: Fetch;
}

export type HandlerResult =
  | { status: "skipped"; reason: string }
  | { status: "done"; push?: DispatchSummary; removedFiles?: number };

export async function handlePostCreated(deps: Deps, postId: string): Promise<HandlerResult> {
  const context = await deps.store.loadPostContext(postId);
  if (!context) return { status: "skipped", reason: "post_not_found" };
  if (context.coupleStatus !== "active") return { status: "skipped", reason: "couple_not_active" };
  if (!deps.apns) return { status: "skipped", reason: "apns_not_configured" };
  if (!context.recipientDevices.length) return { status: "skipped", reason: "no_devices" };

  const { post } = context;
  const needsThumbnail = post.kind !== "note" && post.thumb_path;
  const thumbnailURL = needsThumbnail
    ? await deps.store.signThumbnail(post.thumb_path!, THUMBNAIL_URL_TTL_SECONDS)
    : null;

  const payload = postAlertPayload({
    post,
    senderName: context.senderName,
    preview: context.recipientPreview,
    thumbnailURL,
  });

  const push = await dispatchToDevices({
    config: deps.apns,
    store: deps.store,
    devices: context.recipientDevices,
    payload,
    pushType: "alert",
    collapseId: post.id,
    includeWidgetPush: true,
    fetchImpl: deps.fetchImpl,
  });
  return { status: "done", push };
}

export interface CoupleEvent {
  event: "partner_joined" | "ended";
  couple_id: string;
  user_ids: string[];
}

export async function handleCoupleEvent(deps: Deps, event: CoupleEvent): Promise<HandlerResult> {
  if (event.event === "partner_joined") {
    const [inviterId, joinerId] = event.user_ids;
    if (!deps.apns) return { status: "skipped", reason: "apns_not_configured" };
    const joinerName = (await deps.store.displayName(joinerId)) ?? "";
    const push = await dispatchToDevices({
      config: deps.apns,
      store: deps.store,
      devices: await deps.store.devicesOf([inviterId]),
      payload: partnerJoinedPayload({ coupleId: event.couple_id, partnerId: joinerId, partnerName: joinerName }),
      pushType: "alert",
      includeWidgetPush: true,
      fetchImpl: deps.fetchImpl,
    });
    return { status: "done", push };
  }

  // Ended: remove shared media first (privacy), then tell both phones to reset their widgets.
  const removedFiles = await deps.store.removeStorageFolder(`couples/${event.couple_id}`);
  if (!deps.apns) return { status: "done", removedFiles };
  const push = await dispatchToDevices({
    config: deps.apns,
    store: deps.store,
    devices: await deps.store.devicesOf(event.user_ids.filter(Boolean)),
    payload: coupleEndedPayload(event.couple_id),
    pushType: "background",
    includeWidgetPush: true,
    fetchImpl: deps.fetchImpl,
  });
  return { status: "done", push, removedFiles };
}

export function parseCoupleEvent(body: unknown): CoupleEvent | null {
  if (!body || typeof body !== "object") return null;
  const { event, couple_id, user_ids } = body as Record<string, unknown>;
  if (event !== "partner_joined" && event !== "ended") return null;
  if (typeof couple_id !== "string" || !Array.isArray(user_ids)) return null;
  return { event, couple_id, user_ids: user_ids.filter((id): id is string => typeof id === "string") };
}
