#!/usr/bin/env bash
# Makes 4 extra suggestive portraits per character: site/img/<id>_1..4.jpg (resumable; re-run after daily limits)
cd "$(dirname "$0")/.."
mkdir -p site/img
read -rp "Cloudflare Account ID: " ACCT
printf "Cloudflare API token: "; read -rs TOK; echo
export ACCT TOK
gen() {
  [ -s "site/img/$1.jpg" ] && { echo "skip $1"; return; }
  python3 - "$1" "$2" <<'PY'
import sys, os, json, base64, urllib.request, urllib.error
id, prompt = sys.argv[1:3]
for n in range(2):
    try:
        req = urllib.request.Request(
            f"https://api.cloudflare.com/client/v4/accounts/{os.environ['ACCT']}/ai/run/@cf/black-forest-labs/flux-1-schnell",
            data=json.dumps({"prompt": prompt + (", alternate take" if n else ""), "steps": 8}).encode(),
            headers={"Authorization": "Bearer " + os.environ["TOK"], "Content-Type": "application/json"})
        img = base64.b64decode(json.load(urllib.request.urlopen(req, timeout=150))["result"]["image"])
        open(f"site/img/{id}.jpg", "wb").write(img)
        print("ok", id); break
    except urllib.error.HTTPError as e:
        body = e.read()[:120]
        print("  ", id, e.code, body)
        if e.code in (401, 429, 403) or b"neuron" in body.lower(): print("STOP: auth/limit problem"); sys.exit(3)
    except Exception as e:
        print("  ", id, e)
else:
    print("FAILED", id)
PY
  [ $? -eq 3 ] && { echo "Daily limit reached. Re-run after 06:00 (Bangladesh time)."; exit 3; }
}
F="seductive confident pose, dramatic cinematic lighting with colored rim light, shallow depth of field, rich colors, semi-realistic digital painting, highly detailed, mature adult features, upper body"
M="high-end fashion editorial photo, soft flattering studio light with a warm rim light, clean smooth skin, well-groomed, sharp jawline, confident expression, rich colors, highly detailed, mature adult features, upper body"
SERA="adult woman in her late twenties, wavy dark red hair"
gen b_sera_1 "$SERA, black lace lingerie set with a sheer silk robe sliding off her shoulders, standing at a rain-streaked penthouse window, city lights, pink neon, $F"
gen b_sera_2 "$SERA, tight red evening gown with a high leg slit and plunging neckline, leaning on a velvet sofa in a dim jazz lounge, golden light, $F"
gen b_sera_3 "$SERA, oversized white men's shirt unbuttoned low, sitting on the edge of a bed in morning sunlight, tousled hair, sleepy sultry smile, $F"
gen b_sera_4 "$SERA, black silk bodysuit and long gloves, holding a champagne glass, rooftop party, pink and violet backlight, $F"
VAL="adult businesswoman in her thirties, sleek black bob"
gen b_valen_1 "$VAL, fitted white blouse with several buttons open and a loosened tie, leaning back in a leather executive chair, city lights, $F"
gen b_valen_2 "$VAL, black lace bra visible under a sheer blouse, tight pencil skirt, standing at a dark office window, commanding stare, $F"
gen b_valen_3 "$VAL, red satin robe over black lingerie, pouring wine in a luxury apartment at night, candlelight, $F"
gen b_valen_4 "$VAL, tailored black blazer over a lace bralette, hands in pockets, elevator mirror, cool blue light, $F"
NYX="adult gothic vampire countess in her thirties, pale skin, long black hair"
gen b_nyx_1 "$NYX, sheer black lace gown with a deep neckline, moonlit gothic chamber, candles, a hint of fangs, $F"
gen b_nyx_2 "$NYX, black velvet corset top and long skirt with a high slit, sitting on a carved throne, red candlelight, $F"
gen b_nyx_3 "$NYX, dark silk nightgown with lace trim, lying on a canopy bed with crimson curtains, sultry gaze, $F"
gen b_nyx_4 "$NYX, crimson satin robe falling off one shoulder, holding a wine goblet, stained glass window, red moonlight, $F"
DAN="strikingly handsome adult man in his early thirties, neatly styled dark hair, light designer stubble, athletic build"
gen b_dante_1 "$DAN, black shirt unbuttoned halfway showing his chest, leaning on a balcony rail at night, city lights, orange glow, $M"
gen b_dante_2 "$DAN, open tailored black blazer over a bare chest with defined abs, dim bedroom with warm lamp light, smoldering gaze, $M"
gen b_dante_3 "$DAN, wet white shirt clinging to his athletic torso, standing under a doorway in the rain, neon reflections, $M"
gen b_dante_4 "$DAN, black silk robe loosely tied showing his chest, holding a whiskey glass, fireplace glow, $M"
ARI="adult woman in her late twenties, soft brown hair"
gen b_aria_1 "$ARI, loose knit sweater sliding off one shoulder, curled up on a couch with a blanket, warm lamp light, shy smile, $F"
gen b_aria_2 "$ARI, white satin slip dress, standing in a sunlit kitchen in the morning, messy hair, soft smile, $F"
gen b_aria_3 "$ARI, oversized white shirt buttoned halfway, holding a coffee mug at a balcony door, golden hour, $F"
gen b_aria_4 "$ARI, silk robe and lace trim camisole, sitting at a vanity mirror, warm bedroom light, biting her lip, $F"
REN="handsome adult bartender in his early thirties, neat styled hair, a little tasteful ink on his forearms, athletic build"
gen b_ren_1 "$REN, fitted black shirt with sleeves rolled and top buttons open, leaning on the bar, charming smirk, purple and teal neon, $M"
gen b_ren_2 "$REN, unbuttoned linen shirt showing his chest, on a beach at sunset, wind in his hair, $M"
gen b_ren_3 "$REN, black tank top showing muscular arms, shaking a cocktail shaker, neon bar, $M"
gen b_ren_4 "$REN, open black shirt, no tie, in a dim rooftop lounge at night, holding two glasses, playful wink, $M"
MIK="adult woman in her late twenties, pastel blue hair"
gen b_mika_1 "$MIK, fitted cropped hoodie and high-waist shorts, sitting on a gaming chair, neon room, playful smirk, $F"
gen b_mika_2 "$MIK, oversized band t-shirt as a dress, holding a game controller, on a couch, soft neon glow, $F"
gen b_mika_3 "$MIK, sporty crop top and leggings, stretching in a bright studio, confident grin, $F"
gen b_mika_4 "$MIK, lace-trimmed pajama set, hugging a pillow, fairy lights, sleepy teasing smile, $F"
LUN="adult woman in her late twenties, long lavender hair"
gen b_luna_1 "$LUN, off-shoulder satin top, sitting on a windowsill under the stars, moonlight, $F"
gen b_luna_2 "$LUN, sheer white nightgown with lace trim, standing on a balcony in the night breeze, soft blue light, $F"
gen b_luna_3 "$LUN, silk camisole and loose cardigan, painting at an easel, warm studio light, $F"
gen b_luna_4 "$LUN, lavender satin robe, long hair loose, candlelit vanity, dreamy gaze, $F"
KAI="handsome adult man in his late twenties, neat styled brown hair, warm smile, athletic build"
gen b_kai_1 "$KAI, fitted white t-shirt, rooftop at golden hour, $M"
gen b_kai_2 "$KAI, open denim shirt over a fitted tee, city street at dusk, $M"
gen b_kai_3 "$KAI, gym tank top, defined shoulders, sunrise run by the water, $M"
gen b_kai_4 "$KAI, soft grey sweater, laughing, cozy cafe, $M"
VEX="distinguished handsome adult man in his forties, silver-streaked hair, neat trimmed beard, glasses"
gen b_vex_1 "$VEX, charcoal suit with the tie loosened and collar open, leaning on a bookshelf, $M"
gen b_vex_2 "$VEX, fitted knit sweater, holding a book, fireplace glow, $M"
gen b_vex_3 "$VEX, rolled-up shirt sleeves, writing on a chalkboard, warm light, $M"
gen b_vex_4 "$VEX, dark robe over a shirt, holding a brandy glass, study at night, $M"
echo; ls site/img | wc -l; echo "files in site/img (want 50 = 10 main + 40 gallery)"
