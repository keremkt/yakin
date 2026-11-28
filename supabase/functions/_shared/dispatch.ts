import { type ApnsConfig, type ApnsMessage, type ApnsResult, type Fetch, sendApns } from "./apns.ts";
import { widgetReloadPayload } from "./payloads.ts";
import type { BackendStore, Device } from "./types.ts";

export interface DispatchSummary {
  sent: number;
  failed: number;
  widgetPushes: number;
  removedTokens: number;
}

/**
 * Sends `payload` to every device, plus a WidgetKit reload push to devices that registered a
 * widget push token (iOS 26+, CLAUDE.md §4.3 step 5). Dead tokens are removed afterwards.
 */
export async function dispatchToDevices(options: {
  config: ApnsConfig;
  store: BackendStore;
  devices: Device[];
  payload: Record<string, unknown>;
  pushType: "alert" | "background";
  collapseId?: string;
  includeWidgetPush: boolean;
  fetchImpl?: Fetch;
}): Promise<DispatchSummary> {
  const { config, store, devices, payload, pushType, collapseId, includeWidgetPush, fetchImpl } = options;

  const messages: ApnsMessage[] = devices.map((device) => ({
    deviceToken: device.apns_token,
    environment: device.apns_environment,
    pushType,
    payload,
    collapseId,
    priority: pushType === "alert" ? 10 : 5,
  }));
  const widgetMessages: ApnsMessage[] = includeWidgetPush
    ? devices
      .filter((device) => device.widget_push_token)
      .map((device) => ({
        deviceToken: device.widget_push_token!,
        environment: device.apns_environment,
        pushType: "widgets" as const,
        payload: widgetReloadPayload(),
      }))
    : [];

  const [results, widgetResults] = await Promise.all([
    Promise.all(messages.map((m) => sendApns(config, m, fetchImpl))),
    Promise.all(widgetMessages.map((m) => sendApns(config, m, fetchImpl))),
  ]);

  const deadApns = results.filter((r) => r.tokenIsDead).map((r) => r.deviceToken);
  const deadWidget = widgetResults.filter((r) => r.tokenIsDead).map((r) => r.deviceToken);
  if (deadApns.length || deadWidget.length) await store.removeDeadTokens(deadApns, deadWidget);

  for (const r of [...results, ...widgetResults].filter((r) => !isSuccess(r))) {
    console.warn(`APNs ${r.status} ${r.reason ?? ""} for …${r.deviceToken.slice(-6)}`);
  }

  return {
    sent: results.filter(isSuccess).length,
    failed: results.filter((r) => !isSuccess(r)).length,
    widgetPushes: widgetResults.filter(isSuccess).length,
    removedTokens: deadApns.length + deadWidget.length,
  };
}

function isSuccess(result: ApnsResult): boolean {
  return result.status === 200;
}
