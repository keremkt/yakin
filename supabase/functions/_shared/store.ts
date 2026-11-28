import { createClient, type SupabaseClient } from "npm:@supabase/supabase-js@2.119.2";
import type { BackendStore, Device, PostContext } from "./types.ts";

export const MEDIA_BUCKET = "media";

export function adminClient(): SupabaseClient {
  const url = Deno.env.get("SUPABASE_URL");
  const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !key) throw new Error("SUPABASE_URL / SUPABASE_SERVICE_ROLE_KEY missing");
  return createClient(url, key, { auth: { persistSession: false, autoRefreshToken: false } });
}

export class SupabaseBackendStore implements BackendStore {
  constructor(private readonly db: SupabaseClient) {}

  async loadPostContext(postId: string): Promise<PostContext | null> {
    const { data: post, error } = await this.db
      .from("posts")
      .select("id, couple_id, sender_id, kind, caption, note_style, is_surprise, thumb_path, created_at")
      .eq("id", postId)
      .maybeSingle();
    if (error) throw error;
    if (!post) return null;

    const { data: couple, error: coupleError } = await this.db
      .from("couples")
      .select("user_a, user_b, status")
      .eq("id", post.couple_id)
      .single();
    if (coupleError) throw coupleError;

    const recipientId: string = couple.user_a === post.sender_id ? couple.user_b : couple.user_a;
    const { data: profiles, error: profileError } = await this.db
      .from("profiles")
      .select("id, display_name, notification_preview")
      .in("id", [post.sender_id, recipientId]);
    if (profileError) throw profileError;

    const sender = profiles?.find((p) => p.id === post.sender_id);
    const recipient = profiles?.find((p) => p.id === recipientId);
    return {
      post,
      coupleStatus: couple.status,
      recipientId,
      senderName: sender?.display_name ?? "",
      recipientPreview: recipient?.notification_preview ?? true,
      recipientDevices: await this.devicesOf([recipientId]),
    };
  }

  async signThumbnail(path: string, expiresInSeconds: number): Promise<string | null> {
    const { data, error } = await this.db.storage.from(MEDIA_BUCKET).createSignedUrl(path, expiresInSeconds);
    if (error) {
      console.warn(`signing ${path} failed: ${error.message}`);
      return null;
    }
    return data.signedUrl;
  }

  async displayName(userId: string): Promise<string | null> {
    const { data } = await this.db.from("profiles").select("display_name").eq("id", userId).maybeSingle();
    return data?.display_name ?? null;
  }

  async devicesOf(userIds: string[]): Promise<Device[]> {
    if (!userIds.length) return [];
    const { data, error } = await this.db
      .from("devices")
      .select("apns_token, apns_environment, widget_push_token")
      .in("user_id", userIds);
    if (error) throw error;
    return data ?? [];
  }

  async removeDeadTokens(apnsTokens: string[], widgetTokens: string[]): Promise<void> {
    if (apnsTokens.length) await this.db.from("devices").delete().in("apns_token", apnsTokens);
    if (widgetTokens.length) {
      await this.db.from("devices").update({ widget_push_token: null }).in("widget_push_token", widgetTokens);
    }
  }

  async removeStorageFolder(prefix: string): Promise<number> {
    const paths = await this.listFilesRecursively(prefix.replace(/\/$/, ""));
    let removed = 0;
    // The Storage API removes at most 1000 objects per call.
    for (let i = 0; i < paths.length; i += 1000) {
      const { data, error } = await this.db.storage.from(MEDIA_BUCKET).remove(paths.slice(i, i + 1000));
      if (error) throw error;
      removed += data?.length ?? 0;
    }
    return removed;
  }

  private async listFilesRecursively(folder: string): Promise<string[]> {
    const files: string[] = [];
    const pageSize = 1000;
    for (let offset = 0; ; offset += pageSize) {
      const { data, error } = await this.db.storage.from(MEDIA_BUCKET).list(folder, { limit: pageSize, offset });
      if (error) throw error;
      for (const entry of data ?? []) {
        const path = `${folder}/${entry.name}`;
        // Folders are returned without an id.
        if (entry.id === null) files.push(...await this.listFilesRecursively(path));
        else files.push(path);
      }
      if (!data || data.length < pageSize) break;
    }
    return files;
  }
}
