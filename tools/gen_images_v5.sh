#!/usr/bin/env bash
cd "$(dirname "$0")/.."
mkdir -p site/img
read -rp "Cloudflare Account ID: " ACCT
printf "Cloudflare API token: "; read -rs TOK; echo
printf "NVIDIA nvapi- key (optional, Enter to skip): "; read -rs NV; echo
export ACCT TOK NV
gen() {
  [ -s "site/img/$1.jpg" ] && { echo "skip $1"; return; }
  python3 - "$1" "$2" <<'PY'
import sys, os, json, base64, urllib.request, urllib.error
id, prompt = sys.argv[1:3]
def post(url, key, body):
    req = urllib.request.Request(url, data=json.dumps(body).encode(),
        headers={"Authorization": "Bearer " + key, "Content-Type": "application/json", "Accept": "application/json"})
    return json.load(urllib.request.urlopen(req, timeout=150))
def cf(p):
    j = post(f"https://api.cloudflare.com/client/v4/accounts/{os.environ['ACCT']}/ai/run/@cf/black-forest-labs/flux-1-schnell",
             os.environ["TOK"], {"prompt": p, "steps": 8})
    return base64.b64decode(j["result"]["image"])
def nv(p):
    j = post("https://ai.api.nvidia.com/v1/genai/black-forest-labs/flux.1-schnell", os.environ["NV"],
             {"prompt": p, "width": 768, "height": 1024, "steps": 4, "seed": 0})
    a = j["artifacts"][0]
    if a.get("finishReason", "SUCCESS") != "SUCCESS": raise Exception("filtered: " + a.get("finishReason"))
    return base64.b64decode(a["base64"])
tries = [("cloudflare", cf)] * 2 + ([("nvidia", nv)] if os.environ.get("NV") else [])
for n, (name, fn) in enumerate(tries):
    try:
        img = fn(prompt + (", alternate take" if n == 1 else ""))
        open(f"site/img/{id}.jpg", "wb").write(img); print("ok", id, "via", name); break
    except urllib.error.HTTPError as e:
        print("  ", id, name, "HTTP", e.code, e.read()[:160])
    except Exception as e:
        print("  ", id, name, e)
else:
    print("FAILED", id)
PY
}
S="seductive confident pose, dramatic cinematic lighting with colored rim light, shallow depth of field, rich saturated colors, semi-realistic digital painting, highly detailed, mature adult features, upper body"
gen b_sera  "adult woman in her late twenties, wavy dark red hair, red satin slip dress with thin straps, lying back on dark silk sheets, looking at the viewer with half-lidded eyes, pink neon glow, $S"
gen b_valen "adult businesswoman in her thirties, sleek black bob, white silk blouse unbuttoned low, leaning on a glass desk, city lights behind her, commanding smirk, $S"
gen b_nyx   "adult gothic vampire countess in her thirties, pale skin, long black hair, sheer crimson velvet gown with deep plunging neckline, candles and red moonlight, a hint of fangs, $S"
gen b_aria  "adult woman in her late twenties, soft brown hair, oversized knit sweater sliding off one shoulder, biting her lip, warm bedroom lamp light, $S"
gen b_mika  "adult woman in her late twenties, pastel blue hair, fitted cropped hoodie and high-waist shorts, sitting on a gaming chair in a neon room, playful smirk, $S"
gen b_luna  "adult woman in her late twenties, long lavender hair, off-shoulder satin top, soft knowing smile, starry night window, moonlight, $S"
M="high-end fashion editorial photo, soft flattering studio light with a subtle warm rim light, clean smooth skin, well-groomed, sharp jawline, confident charismatic expression, rich colors, highly detailed, mature adult features, upper body"
gen b_kai   "handsome adult man in his late twenties, neat styled brown hair, warm genuine smile, fitted charcoal henley, sunset city skyline blurred behind him, $M"
gen b_dante "strikingly handsome adult man in his early thirties, neatly styled dark hair, light designer stubble, intense eyes, black tailored shirt with the top buttons open, deep red and orange moody backdrop, $M"
gen b_ren   "handsome adult bartender in his early thirties, neat styled hair, fitted black shirt with rolled sleeves and the top buttons open, a little tasteful ink on his forearm, charming smirk, purple and teal neon backdrop, $M"
gen b_vex   "distinguished handsome adult man in his forties, silver-streaked hair, neat trimmed beard, glasses, charcoal blazer over a fitted shirt, warm library glow, $M"
