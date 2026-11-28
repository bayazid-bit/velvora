#!/usr/bin/env bash
cd "$(dirname "$0")/.."
mkdir -p site/img
read -rp "Cloudflare Account ID: " ACCT
printf "API token: "; read -rs TOK; echo
gen() {
  [ -s "site/img/$1.jpg" ] && { echo "skip $1"; return; }
  python3 - "$ACCT" "$TOK" "$1" "$2, upper body portrait, cinematic neon lighting, aesthetic, highly detailed, glamour magazine photoshoot, sultry expression, mature adult features" <<'PY'
import sys, json, base64, urllib.request
acct, tok, id, prompt = sys.argv[1:5]
req = urllib.request.Request(
    f"https://api.cloudflare.com/client/v4/accounts/{acct}/ai/run/@cf/black-forest-labs/flux-1-schnell",
    data=json.dumps({"prompt": prompt, "steps": 6}).encode(),
    headers={"Authorization": "Bearer " + tok, "Content-Type": "application/json"})
try:
    j = json.load(urllib.request.urlopen(req, timeout=120))
    open(f"site/img/{id}.jpg", "wb").write(base64.b64decode(j["result"]["image"]))
    print("ok", id)
except Exception as e:
    print("FAILED", id, e)
PY
}
gen b_luna "gentle beautiful woman 24 years old, long lavender hair, soft smile, starry night background, cozy sweater"
gen b_kai "handsome friendly man 25 years old, messy brown hair, warm grin, casual hoodie, city rooftop at dusk"
gen b_sera "confident elegant woman 27 years old, wavy dark red hair, teasing smile, black silk lingerie set with an open robe, moody pink bedroom lighting"
gen b_dante "brooding handsome man 29 years old, dark hair, stubble, open leather jacket over bare chest, rainy street, orange glow"
gen b_mika "cute energetic woman 22 years old, pastel blue hair, gaming headset, neon bedroom, anime style"
gen b_vex "wise distinguished professor 45 years old, grey streaked hair, glasses, tweed jacket, warm library"
gen b_valen "powerful stylish businesswoman 31 years old, sleek bob hair, unbuttoned silk blouse and pencil skirt, stockings, office at night"
gen b_ren "tattooed charming bartender man 28 years old, open shirt showing chest and tattoos, smirk, neon bar background"
gen b_aria "shy sweet woman 23 years old, freckles, soft brown hair, off-the-shoulder knit sweater and shorts, golden hour"
gen b_nyx "mysterious gothic woman, adult vampire countess, pale skin, long black hair, sheer crimson velvet gown with a plunging neckline, candlelit castle"
