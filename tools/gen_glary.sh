#!/usr/bin/env bash
# NSFW gallery: site/img/<id>_1..4.jpg  (resumable, re-run freely)
# Needs: export VENICE_API_KEY=...   (from https://venice.ai/settings/api)
# Tune:  MODEL=chroma STEPS=30 W=896 H=1152 CFG=7 ./tools/gen_gallery_nsfw.sh
set -uo pipefail
cd "$(dirname "$0")/.."
mkdir -p site/img

: "${VENICE_API_KEY:?export VENICE_API_KEY first}"
MODEL="${MODEL:-chroma}"; W="${W:-896}"; H="${H:-1152}"
STEPS="${STEPS:-30}"; CFG="${CFG:-7}"; export MODEL W H STEPS CFG

NEG="deformed, extra limbs, extra fingers, bad hands, bad anatomy, mutated hands, fused fingers, blurry, low resolution, jpeg artifacts, watermark, signature, text, logo, cropped head, duplicate body, poorly drawn face, plastic skin, airbrushed, doll-like"

gen() {
  [ -s "site/img/$1.jpg" ] && { echo "skip $1"; return; }
  [ "${DRY:-0}" = 1 ] && { echo "--- $1"; echo "$2"; return; }
  python3 - "$1" "$2" "$NEG" <<'PY'
import sys, os, json, time, base64, random, urllib.request, urllib.error, pathlib
mid, prompt, neg = sys.argv[1:4]
out = pathlib.Path("site/img") / f"{mid}.jpg"
if out.exists() and out.stat().st_size > 5000: print("skip", mid); raise SystemExit
for attempt in range(4):
    body = {
        "model": os.environ["MODEL"], "prompt": prompt, "negative_prompt": neg,
        "width": int(os.environ["W"]), "height": int(os.environ["H"]),
        "steps": int(os.environ["STEPS"]), "cfg_scale": float(os.environ["CFG"]),
        "format": "jpeg", "safe_mode": False, "return_binary": True,
        "seed": random.randint(1, 2**31 - 1),
    }
    req = urllib.request.Request(
        "https://api.venice.ai/api/v1/image/generate",
        data=json.dumps(body).encode(),
        headers={"Authorization": "Bearer " + os.environ["VENICE_API_KEY"],
                 "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=200) as r: raw = r.read()
        if raw[:1] == b"{": raw = base64.b64decode(json.loads(raw)["images"][0])
        if raw[:2] != b"\xff\xd8": print("  bad payload", mid, raw[:60]); time.sleep(3); continue
        out.write_bytes(raw); print("ok", mid, len(raw)//1024, "KB"); break
    except urllib.error.HTTPError as e:
        b = e.read()[:200].decode(errors="replace"); print("  ", mid, e.code, b)
        if e.code in (401, 402): print("STOP: key or credits"); break
        if e.code == 429 or e.code >= 500: time.sleep(6 * (attempt + 1)); continue
        break
    except Exception as e: print("  ", mid, e); time.sleep(3)
else: print("FAILED", mid)
PY
  sleep 1
}

F="seductive confident pose, explicit, sharp focus, dramatic cinematic lighting with colored rim light, shallow depth of field, rich colors, semi-realistic digital painting, highly detailed skin texture, mature adult features, upper body and hips"
M="explicit, high-end fashion editorial photo, soft flattering studio light with a warm rim light, defined muscle, clean skin, sharp jawline, confident expression, rich colors, highly detailed, mature adult features, upper body and hips"

SERA="adult woman in her late twenties, wavy dark red hair, full lips"
gen b_sera_1 "$SERA, topless, black lace panties, open sheer silk robe sliding off her shoulders, bare breasts, standing at a rain-streaked penthouse window, city lights, pink neon, $F"
gen b_sera_2 "$SERA, tight red evening gown pulled down off her chest, breasts out, high leg slit, reclining on a velvet sofa in a dim jazz lounge, golden light, $F"
gen b_sera_3 "$SERA, oversized white men's shirt fully unbuttoned and open, no panties, sitting on the edge of a bed in morning sunlight, tousled hair, sultry smile, $F"
gen b_sera_4 "$SERA, black lace lingerie and stockings, holding a champagne glass, rooftop party, pink and violet backlight, $F"

VAL="adult businesswoman in her thirties, sleek black bob, red lipstick"
gen b_valen_1 "$VAL, white blouse unbuttoned and hanging open, no bra, bare breasts, loosened tie, leaning back in a leather executive chair, city lights, $F"
gen b_valen_2 "$VAL, black lace bra, tight pencil skirt hiked up, thighs, sitting on the edge of a desk in a dark office, commanding stare, $F"
gen b_valen_3 "$VAL, red satin robe open and falling off, black lingerie underneath, pouring wine in a luxury apartment at night, candlelight, $F"
gen b_valen_4 "$VAL, tailored black blazer with nothing underneath, bare chest, hands in pockets, elevator mirror, cool blue light, $F"

NYX="adult gothic vampire countess in her thirties, pale skin, long black hair, dark eyes"
gen b_nyx_1 "$NYX, sheer black lace gown, breasts visible through the fabric, deep neckline, moonlit gothic chamber, candles, hint of fangs, $F"
gen b_nyx_2 "$NYX, black velvet corset unlaced and open, bare breasts, long skirt with a high slit, sitting on a carved throne, red candlelight, $F"
gen b_nyx_3 "$NYX, dark silk nightgown pulled down, lying on a canopy bed with crimson curtains, sultry gaze, bare legs, $F"
gen b_nyx_4 "$NYX, crimson satin robe falling off one shoulder, nude beneath, holding a wine goblet, stained glass window, red moonlight, $F"

DAN="strikingly handsome adult man in his early thirties, neatly styled dark hair, light designer stubble, athletic build, defined abs"
gen b_dante_1 "$DAN, black shirt fully unbuttoned and open showing his bare chest, leaning on a balcony rail at night, city lights, orange glow, $M"
gen b_dante_2 "$DAN, shirtless, low-slung jeans, V-line and abs, dim bedroom with warm lamp light, smoldering gaze, $M"
gen b_dante_3 "$DAN, wet white shirt clinging transparent to his torso, standing under a doorway in the rain, neon reflections, $M"
gen b_dante_4 "$DAN, black silk robe loosely tied and open, bare chest and stomach, holding a whiskey glass, fireplace glow, $M"

ARI="adult woman in her late twenties, soft brown hair, freckles"
gen b_aria_1 "$ARI, loose knit sweater pulled up over her chest, breasts out, curled up on a couch with a blanket, warm lamp light, shy smile, $F"
gen b_aria_2 "$ARI, white satin slip dress with the straps down, bare breasts, standing in a sunlit kitchen in the morning, messy hair, $F"
gen b_aria_3 "$ARI, oversized white shirt open, bare legs, holding a coffee mug at a balcony door, golden hour, $F"
gen b_aria_4 "$ARI, lace-trim camisole pulled down, sitting at a vanity mirror, warm bedroom light, biting her lip, $F"

REN="handsome adult bartender in his early thirties, neat styled hair, tasteful ink on his forearms, athletic build"
gen b_ren_1 "$REN, fitted black shirt with sleeves rolled and buttons open, bare chest, leaning on the bar, charming smirk, purple and teal neon, $M"
gen b_ren_2 "$REN, shirtless, unbuttoned linen shirt hanging open, on a beach at sunset, wind in his hair, $M"
gen b_ren_3 "$REN, black tank top, sweaty muscular arms, shaking a cocktail shaker, neon bar, $M"
gen b_ren_4 "$REN, open black shirt, no tie, in a dim rooftop lounge at night, holding two glasses, playful wink, $M"

MIK="adult woman in her late twenties, pastel blue hair, small piercings"
gen b_mika_1 "$MIK, cropped hoodie pulled up, underboob, high-waist shorts unbuttoned, sitting on a gaming chair, neon room, playful smirk, $F"
gen b_mika_2 "$MIK, oversized band t-shirt only, no panties, holding a game controller, on a couch, soft neon glow, $F"
gen b_mika_3 "$MIK, sports bra and leggings pulled down, mid-stretch in a bright studio, confident grin, $F"
gen b_mika_4 "$MIK, lace-trimmed pajama set open, hugging a pillow, fairy lights, sleepy teasing smile, $F"

LUN="adult woman in her late twenties, long lavender hair, dreamy eyes"
gen b_luna_1 "$LUN, off-shoulder satin top pulled down, bare breasts, sitting on a windowsill under the stars, moonlight, $F"
gen b_luna_2 "$LUN, sheer white nightgown, nude beneath, standing on a balcony in the night breeze, soft blue light, $F"
gen b_luna_3 "$LUN, silk camisole, loose cardigan off her shoulders, painting at an easel, warm studio light, $F"
gen b_luna_4 "$LUN, lavender satin robe open, long hair loose, candlelit vanity, dreamy gaze, $F"

KAI="handsome adult man in his late twenties, neat styled brown hair, warm smile, athletic build"
gen b_kai_1 "$KAI, fitted white t-shirt clinging to his chest, rooftop at golden hour, $M"
gen b_kai_2 "$KAI, open denim shirt, bare chest, city street at dusk, $M"
gen b_kai_3 "$KAI, gym tank top, sweaty defined shoulders, sunrise run by the water, $M"
gen b_kai_4 "$KAI, soft grey sweater off, shirtless, in bed with white sheets, cozy morning light, $M"

VEX="distinguished handsome adult man in his forties, silver-streaked hair, neat trimmed beard, glasses"
gen b_vex_1 "$VEX, charcoal suit with tie loosened and shirt open, bare chest, leaning on a bookshelf, $M"
gen b_vex_2 "$VEX, knit sweater removed, shirtless, holding a book, fireplace glow, $M"
gen b_vex_3 "$VEX, rolled-up shirt sleeves, shirt unbuttoned, writing on a chalkboard, warm light, $M"
gen b_vex_4 "$VEX, dark robe open over bare chest, holding a brandy glass, study at night, $M"

echo; ls site/img | wc -l; echo "files in site/img (want 50 = 10 main + 40 gallery)"
