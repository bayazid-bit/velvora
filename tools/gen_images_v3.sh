#!/usr/bin/env bash
cd "$(dirname "$0")/.."
mkdir -p site/img
read -rp "Cloudflare Account ID: " ACCT
printf "Cloudflare API token: "; read -rs TOK; echo
printf "Hugging Face token (optional, Enter to skip): "; read -rs HF; echo
export ACCT TOK HF
gen() {
  [ -s "site/img/$1.jpg" ] && { echo "skip $1"; return; }
  python3 - "$1" "$2" <<'PY'
import sys, os, json, base64, urllib.request
id, prompt = sys.argv[1:3]
acct, tok, hf = os.environ["ACCT"], os.environ["TOK"], os.environ.get("HF", "")
def cf():
    req = urllib.request.Request(
        f"https://api.cloudflare.com/client/v4/accounts/{acct}/ai/run/@cf/black-forest-labs/flux-1-schnell",
        data=json.dumps({"prompt": prompt, "steps": 8}).encode(),
        headers={"Authorization": "Bearer " + tok, "Content-Type": "application/json"})
    return base64.b64decode(json.load(urllib.request.urlopen(req, timeout=120))["result"]["image"])
def hfm():
    req = urllib.request.Request(
        "https://router.huggingface.co/hf-inference/models/black-forest-labs/FLUX.1-schnell",
        data=json.dumps({"inputs": prompt}).encode(),
        headers={"Authorization": "Bearer " + hf, "Content-Type": "application/json"})
    return urllib.request.urlopen(req, timeout=180).read()
for name, fn, ok in (("cloudflare", cf, True), ("huggingface", hfm, bool(hf))):
    if not ok: continue
    try:
        open(f"site/img/{id}.jpg", "wb").write(fn()); print("ok", id, "via", name); break
    except Exception as e:
        print("  ", id, name, "->", e)
else:
    print("FAILED", id)
PY
}
S="glamour photoshoot, sultry bedroom eyes, mature adult features, upper body portrait, cinematic neon lighting, highly detailed"
gen b_luna  "elegant adult woman in her late twenties, long lavender hair, soft knowing smile, off-shoulder satin top, starry night window, $S"
gen b_mika  "stylish adult woman in her late twenties, pastel blue hair, cropped hoodie and choker, neon gaming room glow, confident smirk, $S"
gen b_aria  "adult woman in her late twenties, soft brown hair, loose white shirt unbuttoned and slipping off one shoulder, warm golden light, $S"
gen b_sera  "confident adult woman in her late twenties, wavy dark red hair, black lace lingerie with a silk robe falling off the shoulders, moody pink bedroom light, $S"
gen b_valen "powerful adult businesswoman in her thirties, sleek bob, unbuttoned silk blouse showing lace bra, pencil skirt, desk in night office, $S"
gen b_nyx   "adult gothic vampire countess in her thirties, pale skin, long black hair, sheer crimson velvet gown with deep plunging neckline, candlelit castle, $S"
gen b_dante "handsome adult man in his thirties, dark stubble, wet white shirt clinging to his chest, rainy street, orange glow, $S"
gen b_ren   "tattooed adult bartender man in his thirties, open shirt showing chest and tattoos, smirk, neon bar, $S"
