# Backend end-to-end test

Runs the real database, Storage and Auth with the Edge Functions and a fake APNs server,
then walks through pairing, posting, ending the couple and deleting an account.

```sh
# 1. Local stack
supabase start -x realtime,studio,logflare,vector,supavisor,mailpit,postgres-meta,imgproxy

# 2. Fake APNs on :9443 (logs requests to apns.log)
deno run --allow-net --allow-write supabase/e2e/mock_apns.ts /tmp/apns.log &

# 3. Functions on :8100 (plain Deno; `supabase functions serve` works too)
#    functions.env: WEBHOOK_SECRET, APNS_KEY_ID, APNS_TEAM_ID, APNS_BUNDLE_ID=com.yakinapp.yakin,
#    APNS_PRIVATE_KEY (any P-256 PKCS#8 key), APNS_HOST_OVERRIDE=http://127.0.0.1:9443,
#    SUPABASE_URL=http://127.0.0.1:54321, SUPABASE_SERVICE_ROLE_KEY=<from supabase status>
deno run --allow-net --allow-env --allow-read --env-file=functions.env supabase/e2e/router.ts &

# 4. Point the database webhooks at the functions (address of the host as seen from the db container)
psql "$DB_URL" -c "select vault.create_secret('http://<host-ip>:8100', 'edge_functions_url')"
psql "$DB_URL" -c "select vault.create_secret('<WEBHOOK_SECRET>', 'webhook_secret')"

# 5. Run
python3 supabase/e2e/e2e.py /tmp/apns.log
```
