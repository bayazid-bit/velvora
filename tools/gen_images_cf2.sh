#!/usr/bin/env bash
cd "$(dirname "$0")/.."
mkdir -p site/img
read -rp "Cloudflare Account ID: " ACCT
printf "API token: "; read -rs TOK; echo
gen() {  # id, prompt
  [ -s "site/img/$1.jpg" ] && { echo "skip $1"; return; }
  python3 - "$ACCT" "$TOK" "$1" "$2" <<'PY'
import sys, json, base64, urllib.request, urllib.error
acct, tok, id, prompt = sys.argv[1:5]
models = [
  ("@cf/black-forest-labs/flux-1-schnell", {"prompt": prompt, "steps": 6}),
  ("@cf/lykon/dreamshaper-8-lcm", {"prompt": prompt, "width": 512, "height": 768}),
  ("@cf/bytedance/stable-diffusion-xl-lightning", {"prompt": prompt, "width": 768, "height": 1024}),
  ("@cf/stabilityai/stable-diffusion-xl-base-1.0", {"prompt": prompt, "width": 768, "height": 1024}),
]
for m, body in models:
    req = urllib.request.Request(
        f"https://api.cloudflare.com/client/v4/accounts/{acct}/ai/run/{m}",
        data=json.dumps(body).encode(),
        headers={"Authorization": "Bearer " + tok, "Content-Type": "application/json"})
    try:
        r = urllib.request.urlopen(req, timeout=120)
        data = r.read()
        if r.headers.get("Content-Type", "").startswith("image/"):
            img = data
        else:
            img = base64.b64decode(json.loads(data)["result"]["image"])
        open(f"site/img/{id}.jpg", "wb").write(img)
        print("ok", id, "via", m.split("/")[-1]); break
    except Exception as e:
        print("  ", id, m.split("/")[-1], "->", e)
else:
    print("FAILED", id)
PY
}
S="upper body portrait, cinematic neon lighting, aesthetic, highly detailed"
gen b_luna  "gentle beautiful woman 24 years old, long lavender hair, soft smile, starry night background, cozy sweater, $S"
gen b_mika  "cute energetic young woman, pastel blue hair, gaming headset, neon bedroom, anime style, $S"
gen b_aria  "sweet shy woman, freckles, soft brown hair, cozy knit sweater, golden hour, $S"
gen b_valen "powerful stylish businesswoman 31 years old, sleek bob hair, tailored blazer, city skyline night office, $S"
gen b_kai   "handsome friendly man 25 years old, messy brown hair, warm grin, casual hoodie, city rooftop at dusk, $S"
gen b_sera  "confident elegant woman 27 years old, wavy dark red hair, teasing smile, black silk lingerie set with an open robe, moody pink bedroom lighting, glamour photoshoot, mature adult features, $S"
gen b_dante "brooding handsome man 29 years old, dark hair, stubble, open leather jacket, rainy street, orange glow, $S"
gen b_vex   "wise distinguished professor 45 years old, grey streaked hair, glasses, tweed jacket, warm library, $S"
gen b_ren   "tattooed charming bartender man 28 years old, open shirt showing tattoos, smirk, neon bar background, $S"
gen b_nyx   "mysterious gothic woman, adult vampire countess, pale skin, long black hair, sheer crimson velvet gown with plunging neckline, candlelit castle, mature adult features, $S"
