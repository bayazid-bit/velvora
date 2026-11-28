#!/usr/bin/env bash
cd "$(dirname "$0")/.."
mkdir -p site/img
read -rp "Cloudflare Account ID: " ACCT
printf "Cloudflare API token: "; read -rs TOK; echo
export ACCT TOK
gen() {
  [ -s "site/img/$1.jpg" ] && { echo "skip $1"; return; }
  python3 - "$1" "$2" <<'PY'
import sys, os, json, base64, random, urllib.request
id, prompt = sys.argv[1:3]
for attempt in range(3):
    try:
        req = urllib.request.Request(
            f"https://api.cloudflare.com/client/v4/accounts/{os.environ['ACCT']}/ai/run/@cf/black-forest-labs/flux-1-schnell",
            data=json.dumps({"prompt": prompt, "steps": 8, "seed": random.randint(1, 10**6)}).encode(),
            headers={"Authorization": "Bearer " + os.environ["TOK"], "Content-Type": "application/json"})
        img = base64.b64decode(json.load(urllib.request.urlopen(req, timeout=120))["result"]["image"])
        open(f"site/img/{id}.jpg", "wb").write(img)   # written only after success
        print("ok", id); break
    except Exception as e:
        print("  retry", id, e)
else:
    print("FAILED", id)
PY
}
S="seductive confident pose, dramatic cinematic lighting with colored rim light, shallow depth of field, rich saturated colors, semi-realistic digital painting, highly detailed, mature adult features, upper body"
gen b_sera  "adult woman in her late twenties, wavy dark red hair, red satin slip dress with thin straps, lying back on dark silk sheets, looking at the viewer with half-lidded eyes, pink neon glow, $S"
gen b_valen "adult businesswoman in her thirties, sleek black bob, white silk blouse unbuttoned low, leaning on a glass desk, city lights behind her, commanding smirk, $S"
gen b_nyx   "adult gothic vampire countess in her thirties, pale skin, long black hair, sheer crimson velvet gown with deep plunging neckline, candles and red moonlight, a hint of fangs, $S"
gen b_dante "handsome adult man in his thirties, dark stubble, wet white shirt open at the chest, standing in the rain, orange streetlight glow, intense stare, $S"
gen b_ren   "tattooed adult bartender man in his thirties, open shirt showing chest and tattoos, leaning on the bar, wicked smile, purple and teal neon, $S"
gen b_aria  "adult woman in her late twenties, soft brown hair, oversized knit sweater sliding off one shoulder, biting her lip, warm bedroom lamp light, $S"
gen b_mika  "adult woman in her late twenties, pastel blue hair, oversized gaming jersey as a dress, bare legs, sitting on a bed in a neon room, playful smirk, $S"
gen b_luna  "adult woman in her late twenties, long lavender hair, off-shoulder satin top, soft knowing smile, starry night window, moonlight, $S"
gen b_kai   "handsome adult man in his late twenties, messy brown hair, warm grin, fitted t-shirt, rooftop at golden hour, $S"
gen b_vex   "distinguished adult professor in his forties, silver-streaked hair, glasses, tweed jacket, warm library glow, $S"
