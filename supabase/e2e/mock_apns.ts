// Records APNs-style requests to a JSONL file and answers 200 (410 for tokens starting with "dead").
const log = Deno.args[0];
Deno.serve({ port: 9443, hostname: "0.0.0.0" }, async (req) => {
  const url = new URL(req.url);
  const token = url.pathname.split("/").pop()!;
  const entry = {
    path: url.pathname,
    pushType: req.headers.get("apns-push-type"),
    topic: req.headers.get("apns-topic"),
    priority: req.headers.get("apns-priority"),
    collapseId: req.headers.get("apns-collapse-id"),
    auth: (req.headers.get("authorization") ?? "").slice(0, 12),
    body: await req.json(),
  };
  await Deno.writeTextFile(log, JSON.stringify(entry) + "\n", { append: true });
  if (token.startsWith("dead")) return new Response(JSON.stringify({ reason: "Unregistered" }), { status: 410 });
  return new Response(null, { status: 200 });
});
