// Runs the three Edge Functions in one Deno process on :8100, routing by the last path segment.
const handlers: Record<string, (req: Request) => Response | Promise<Response>> = {};
const realServe = Deno.serve;
for (const name of ["on-post-created", "on-couple-updated", "delete-account"]) {
  // deno-lint-ignore no-explicit-any
  (Deno as any).serve = (handler: (req: Request) => Response | Promise<Response>) => {
    handlers[name] = handler;
    return { finished: Promise.resolve() };
  };
  await import(new URL(`../functions/${name}/index.ts`, import.meta.url).href);
}
(Deno as unknown as { serve: typeof realServe }).serve = realServe;
realServe({ port: 8100, hostname: "0.0.0.0" }, (req) => {
  const name = new URL(req.url).pathname.split("/").filter(Boolean).pop() ?? "";
  const handler = handlers[name];
  return handler ? handler(req) : new Response("not found", { status: 404 });
});
