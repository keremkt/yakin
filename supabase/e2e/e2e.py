import json, time, urllib.request, base64, random, subprocess, sys, os
REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
API = "http://127.0.0.1:54321"
FN = "http://127.0.0.1:8100"
LOG = sys.argv[1]
status = json.loads(subprocess.check_output(["supabase", "status", "-o", "json"], cwd=REPO, stderr=subprocess.DEVNULL))
ANON = status["ANON_KEY"]
opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))

def req(method, url, token=None, body=None, headers=None, raw=None, ctype="application/json"):
    h = {"apikey": ANON, "Content-Type": ctype}
    if token: h["Authorization"] = "Bearer " + token
    h.update(headers or {})
    data = raw if raw is not None else (json.dumps(body).encode() if body is not None else None)
    r = urllib.request.Request(url, data=data, method=method, headers=h)
    try:
        with opener.open(r) as resp:
            raw_bytes = resp.read()
            if "json" not in (resp.headers.get("content-type") or ""):
                return resp.status, raw_bytes
            text = raw_bytes.decode()
            return resp.status, (json.loads(text) if text else None)
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()

def signup(name):
    s, d = req("POST", f"{API}/auth/v1/signup", body={"email": f"{name}{random.randint(0,10**9)}@e2e.local", "password": "Passw0rd!xyz"})
    tok = d["access_token"]
    p = tok.split(".")[1]; p += "=" * (-len(p) % 4)
    return tok, json.loads(base64.urlsafe_b64decode(p))["sub"]

def log():
    try: return [json.loads(l) for l in open(LOG)]
    except FileNotFoundError: return []

def wait_for(n, timeout=15):
    t = time.time()
    while time.time() - t < timeout:
        if len(log()) >= n: return log()
        time.sleep(0.5)
    raise SystemExit(f"expected {n} APNs requests, got {len(log())}: {log()}")

def check(cond, msg):
    print(("✔ " if cond else "✘ ") + msg)
    if not cond: raise SystemExit(1)

TA, UA = signup("ayse"); TB, UB = signup("burak")
req("POST", f"{API}/rest/v1/profiles", TA, {"id": UA, "display_name": "Ayşe"})
req("POST", f"{API}/rest/v1/profiles", TB, {"id": UB, "display_name": "Burak"})
A_TOKEN = "a1" * 32; B_TOKEN = "b2" * 32; B_DEAD = "dead" + "0" * 60
req("POST", f"{API}/rest/v1/rpc/register_device", TA, {"p_apns_token": A_TOKEN, "p_apns_environment": "sandbox", "p_widget_push_token": "c3" * 32})
req("POST", f"{API}/rest/v1/rpc/register_device", TB, {"p_apns_token": B_TOKEN, "p_apns_environment": "production"})
req("POST", f"{API}/rest/v1/rpc/register_device", TB, {"p_apns_token": B_DEAD, "p_apns_environment": "production"})

# 1. Pairing -> inviter notified
s, inv = req("POST", f"{API}/rest/v1/rpc/create_invite", TA, {})
code, couple = inv[0]["code"], inv[0]["couple_id"]
s, res = req("POST", f"{API}/rest/v1/rpc/accept_invite", TB, {"p_code": code})
check("couple_id" in res, "B joined A's invite")
entries = wait_for(2)  # alert + widget push to A
alert = [e for e in entries if e["pushType"] == "alert"]
check(len(alert) == 1 and alert[0]["path"].endswith(A_TOKEN), "partner_joined alert went only to the inviter")
check(alert[0]["body"]["aps"]["alert"] == {"loc-key": "push.partnerJoined", "loc-args": ["Burak"]}, "alert names the joiner")
check(alert[0]["auth"].startswith("bearer eyJ"), "request carries a provider JWT")
widget = [e for e in entries if e["pushType"] == "widgets"]
check(len(widget) == 1 and widget[0]["topic"] == "com.yakinapp.yakin.push-type.widgets", "widget push uses the widgets topic")

# 2. Photo post -> B notified with signed thumbnail URL; dead token removed
post_id = "10000000-0000-4000-8000-%012d" % random.randint(0, 10**11)
thumb = f"couples/{couple}/posts/{post_id}/thumb.jpg"
full = f"couples/{couple}/posts/{post_id}/full.jpg"
img = open(f"{REPO}/Yakin/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png", "rb").read()
for path in (thumb, full):
    s, _ = req("POST", f"{API}/storage/v1/object/media/{path}", TA, raw=img, ctype="image/jpeg")
    check(s == 200, f"uploaded {path.split('/')[-1]}")
s, _ = req("POST", f"{API}/rest/v1/posts", TA, {"id": post_id, "couple_id": couple, "kind": "photo", "media_path": full, "thumb_path": thumb, "caption": "kahve ☕️"})
check(s == 201, "photo post inserted")
entries = wait_for(4)[2:]
to_b = [e for e in entries if e["path"].endswith(B_TOKEN)]
check(len(to_b) == 1, "B's device got the alert")
body = to_b[0]["body"]
check(body["aps"]["mutable-content"] == 1 and body["aps"]["alert"]["loc-key"] == "push.post.photoWithCaption", "alert is mutable with photo caption key")
check(body["yakin"]["post"]["id"] == post_id and body["yakin"]["sender_name"] == "Ayşe", "payload carries post and sender")
check(to_b[0]["collapseId"] == post_id, "collapse id is the post id")
thumb_url = body["yakin"]["thumb_url"]
s, dl = req("GET", API + "/storage/v1" + thumb_url.split("/storage/v1", 1)[1])
check(s == 200 and dl == img, "signed thumbnail URL downloads the uploaded file without auth")
time.sleep(1)
s, devs = req("GET", f"{API}/rest/v1/devices?select=apns_token", TB)
check([d["apns_token"] for d in devs] == [B_TOKEN], "unregistered token was removed")

# 3. Note with preview off
s, _ = req("PATCH", f"{API}/rest/v1/profiles?id=eq.{UB}", TB, {"notification_preview": False})
check(s == 204, "B turned notification preview off")
s, _ = req("POST", f"{API}/rest/v1/posts", TA, {"couple_id": couple, "kind": "note", "caption": "Akşam ararım 🌙", "note_style": "sage"})
entries = wait_for(5)[4:]
check(entries[0]["body"]["aps"]["alert"] == {"title": "Ayşe", "loc-key": "push.post.generic"}, "preview off hides the note text")
check(entries[0]["body"]["yakin"]["post"]["caption"] == "Akşam ararım 🌙", "extension still receives the note for the widget")

# 4. B ends the couple -> media deleted, both phones get a silent push
s, ended = req("POST", f"{API}/rest/v1/rpc/end_my_couple", TB, {})
check(ended == couple, "end_my_couple returns the couple")
entries = wait_for(8)[5:]
bg = [e for e in entries if e["pushType"] == "background"]
check(len(bg) == 2 and all(e["body"]["yakin"]["type"] == "couple_ended" and e["priority"] == "5" for e in bg), "silent couple_ended push to both")
time.sleep(1)
s, files = req("POST", f"{API}/storage/v1/object/list/media", status["SERVICE_ROLE_KEY"], {"prefix": f"couples/{couple}/posts/{post_id}"})
check(files == [], "couple media removed from Storage")
s, posts = req("GET", f"{API}/rest/v1/posts?select=id", TA)
check(posts == [], "posts are gone")

# 5. Delete account
s, res = req("POST", f"{FN}/delete-account", TA, {})
check(s == 200 and res == {"deleted": True}, "delete-account succeeded")
s, _ = req("GET", f"{API}/auth/v1/user", TA)
check(s in (401, 403, 404), f"deleted user can no longer use the session ({s})")
s, res = req("POST", f"{FN}/delete-account", None, {})
check(s == 401, "delete-account without a session is rejected")
print("E2E OK")
