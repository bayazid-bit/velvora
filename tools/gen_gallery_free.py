#!/usr/bin/env python3
"""Free NSFW gallery generator -> site/img/<id>.jpg (resumable).
Providers: horde (default, real NSFW, queue) | pollinations (fast, softer).
Optional: export HORDE_API_KEY=<free key from stablehorde.net/register>
"""
import argparse, base64, json, os, random, time
import urllib.error, urllib.parse, urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "site" / "img"
STOP = ROOT / ".horde_stop"
API = "https://stablehorde.net/api/v2"
MAXSEED = 999_999_999
NEG = ("deformed, extra limbs, extra fingers, bad hands, bad anatomy, mutated hands, "
       "fused fingers, blurry, low quality, jpeg artifacts, watermark, text, logo, "
       "cropped head, poorly drawn face, plastic skin")

MODELS = ["CyberRealistic", "Realistic Vision", "DreamShaper", "Deliberate", "AlbedoBase XL (SDXL)", "Juggernaut XL"]
PONY_MODELS = ["CyberRealistic Pony", "Pony Diffusion V6 XL", "Illustrious-XL"]
PONY_TAGS = "score_9, score_8_up, score_7_up, "

F = ("seductive confident pose, explicit, sharp focus, dramatic cinematic lighting with "
     "colored rim light, shallow depth of field, rich colors, semi-realistic digital "
     "painting, highly detailed skin texture, mature adult features, upper body and hips")
M = ("explicit, high-end fashion editorial photo, soft flattering studio light with a warm "
     "rim light, defined muscle, clean skin, sharp jawline, confident expression, rich "
     "colors, highly detailed, mature adult features, upper body and hips")

SERA = "adult woman in her late twenties, wavy dark red hair, full lips"
VAL = "adult businesswoman in her thirties, sleek black bob, red lipstick"
NYX = "adult gothic vampire countess in her thirties, pale skin, long black hair, dark eyes"
DAN = ("strikingly handsome adult man in his early thirties, neatly styled dark hair, "
       "light designer stubble, athletic build, defined abs")
ARI = "adult woman in her late twenties, soft brown hair, freckles"
REN = ("handsome adult bartender in his early thirties, neat styled hair, tasteful ink "
       "on his forearms, athletic build")
MIK = "adult woman in her late twenties, pastel blue hair, small piercings"
LUN = "adult woman in her late twenties, long lavender hair, dreamy eyes"
KAI = "handsome adult man in his late twenties, neat styled brown hair, warm smile, athletic build"
VEX = "distinguished handsome adult man in his forties, silver-streaked hair, neat trimmed beard, glasses"

PROMPTS = {
 "b_sera_1": f"{SERA}, topless, black lace panties, open sheer silk robe sliding off her shoulders, bare breasts, standing at a rain-streaked penthouse window, city lights, pink neon, {F}",
 "b_sera_2": f"{SERA}, tight red evening gown pulled down off her chest, breasts out, high leg slit, reclining on a velvet sofa in a dim jazz lounge, golden light, {F}",
 "b_sera_3": f"{SERA}, oversized white men's shirt fully unbuttoned and open, no panties, sitting on the edge of a bed in morning sunlight, tousled hair, sultry smile, {F}",
 "b_sera_4": f"{SERA}, black lace lingerie and stockings, holding a champagne glass, rooftop party, pink and violet backlight, {F}",
 "b_valen_1": f"{VAL}, white blouse unbuttoned and hanging open, no bra, bare breasts, loosened tie, leaning back in a leather executive chair, city lights, {F}",
 "b_valen_2": f"{VAL}, black lace bra, tight pencil skirt hiked up, thighs, sitting on the edge of a desk in a dark office, commanding stare, {F}",
 "b_valen_3": f"{VAL}, red satin robe open and falling off, black lingerie underneath, pouring wine in a luxury apartment at night, candlelight, {F}",
 "b_valen_4": f"{VAL}, tailored black blazer with nothing underneath, bare chest, hands in pockets, elevator mirror, cool blue light, {F}",
 "b_nyx_1": f"{NYX}, sheer black lace gown, breasts visible through the fabric, deep neckline, moonlit gothic chamber, candles, hint of fangs, {F}",
 "b_nyx_2": f"{NYX}, black velvet corset unlaced and open, bare breasts, long skirt with a high slit, sitting on a carved throne, red candlelight, {F}",
 "b_nyx_3": f"{NYX}, dark silk nightgown pulled down, lying on a canopy bed with crimson curtains, sultry gaze, bare legs, {F}",
 "b_nyx_4": f"{NYX}, crimson satin robe falling off one shoulder, nude beneath, holding a wine goblet, stained glass window, red moonlight, {F}",
 "b_dante_1": f"{DAN}, black shirt fully unbuttoned and open showing his bare chest, leaning on a balcony rail at night, city lights, orange glow, {M}",
 "b_dante_2": f"{DAN}, shirtless, low-slung jeans, V-line and abs, dim bedroom with warm lamp light, smoldering gaze, {M}",
 "b_dante_3": f"{DAN}, wet white shirt clinging transparent to his torso, standing under a doorway in the rain, neon reflections, {M}",
 "b_dante_4": f"{DAN}, black silk robe loosely tied and open, bare chest and stomach, holding a whiskey glass, fireplace glow, {M}",
 "b_aria_1": f"{ARI}, loose knit sweater pulled up over her chest, breasts out, curled up on a couch with a blanket, warm lamp light, shy smile, {F}",
 "b_aria_2": f"{ARI}, white satin slip dress with the straps down, bare breasts, standing in a sunlit kitchen in the morning, messy hair, {F}",
 "b_aria_3": f"{ARI}, oversized white shirt open, bare legs, holding a coffee mug at a balcony door, golden hour, {F}",
 "b_aria_4": f"{ARI}, lace-trim camisole pulled down, sitting at a vanity mirror, warm bedroom light, biting her lip, {F}",
 "b_ren_1": f"{REN}, fitted black shirt with sleeves rolled and buttons open, bare chest, leaning on the bar, charming smirk, purple and teal neon, {M}",
 "b_ren_2": f"{REN}, shirtless, unbuttoned linen shirt hanging open, on a beach at sunset, wind in his hair, {M}",
 "b_ren_3": f"{REN}, black tank top, sweaty muscular arms, shaking a cocktail shaker, neon bar, {M}",
 "b_ren_4": f"{REN}, open black shirt, no tie, in a dim rooftop lounge at night, holding two glasses, playful wink, {M}",
 "b_mika_1": f"{MIK}, cropped hoodie pulled up, underboob, high-waist shorts unbuttoned, sitting on a gaming chair, neon room, playful smirk, {F}",
 "b_mika_2": f"{MIK}, oversized band t-shirt only, no panties, holding a game controller, on a couch, soft neon glow, {F}",
 "b_mika_3": f"{MIK}, sports bra and leggings pulled down, mid-stretch in a bright studio, confident grin, {F}",
 "b_mika_4": f"{MIK}, lace-trimmed pajama set open, hugging a pillow, fairy lights, sleepy teasing smile, {F}",
 "b_luna_1": f"{LUN}, off-shoulder satin top pulled down, bare breasts, sitting on a windowsill under the stars, moonlight, {F}",
 "b_luna_2": f"{LUN}, sheer white nightgown, nude beneath, standing on a balcony in the night breeze, soft blue light, {F}",
 "b_luna_3": f"{LUN}, silk camisole, loose cardigan off her shoulders, painting at an easel, warm studio light, {F}",
 "b_luna_4": f"{LUN}, lavender satin robe open, long hair loose, candlelit vanity, dreamy gaze, {F}",
 "b_kai_1": f"{KAI}, fitted white t-shirt clinging to his chest, rooftop at golden hour, {M}",
 "b_kai_2": f"{KAI}, open denim shirt, bare chest, city street at dusk, {M}",
 "b_kai_3": f"{KAI}, gym tank top, sweaty defined shoulders, sunrise run by the water, {M}",
 "b_kai_4": f"{KAI}, soft grey sweater off, shirtless, in bed with white sheets, cozy morning light, {M}",
 "b_vex_1": f"{VEX}, charcoal suit with tie loosened and shirt open, bare chest, leaning on a bookshelf, {M}",
 "b_vex_2": f"{VEX}, knit sweater removed, shirtless, holding a book, fireplace glow, {M}",
 "b_vex_3": f"{VEX}, rolled-up shirt sleeves, shirt unbuttoned, writing on a chalkboard, warm light, {M}",
 "b_vex_4": f"{VEX}, dark robe open over bare chest, holding a brandy glass, study at night, {M}",
}


def _req(url, payload=None, headers=None, method=None):
    h = {"Client-Agent": "velvora-gallery:1.0", "Content-Type": "application/json"}
    h.update(headers or {})
    data = json.dumps(payload).encode() if payload is not None else None
    r = urllib.request.Request(url, data=data, headers=h, method=method)
    with urllib.request.urlopen(r, timeout=120) as resp:
        return json.loads(resp.read() or b"{}")


def horde(prompt, w, h, pony):
    key = os.environ.get("HORDE_API_KEY", "0000000000")
    if pony:
        prompt, models = PONY_TAGS + prompt, PONY_MODELS
    else:
        models = MODELS
    jid = _req(f"{API}/generate/async", {
        "prompt": prompt, "nsfw": True, "shared": False, "r2": False,
        "params": {"width": w, "height": h, "steps": int(os.environ.get("STEPS", 18)),
                   "cfg_scale": 6.5, "karras": True, "nsfw": True,
                   "negative_prompt": NEG, "allow_fallback": True,
                   "sampler_name": "k_dpmpp_2m", "models": models},
    }, {"apikey": key})["id"]
    deadline = time.time() + int(os.environ.get("TIMEOUT", 900))
    try:
        while time.time() < deadline:
            time.sleep(12)
            st = _req(f"{API}/generate/check/{jid}", headers={"apikey": key})
            if st.get("done"):
                break
            if st.get("faulted"):
                raise RuntimeError("job faulted")
            print("   queue", st.get("queue_position"), "| eta", st.get("wait_time"), "s")
        else:
            raise RuntimeError("timed out in queue")
        gens = _req(f"{API}/generate/status/{jid}", headers={"apikey": key}).get("generations") or []
        if not gens:
            raise RuntimeError("empty result")
        print("   model:", gens[0].get("model"))
        return base64.b64decode(gens[0]["img"])
    except Exception:
        try: _req(f"{API}/generate/status/{jid}", headers={"apikey": key}, method="DELETE")
        except Exception: pass
        raise


def pollinations(prompt, w, h, pony):
    q = urllib.parse.urlencode({"width": w, "height": h,
                                "model": os.environ.get("MODEL", "flux"),
                                "nologo": "true", "private": "true",
                                "seed": random.randint(1, MAXSEED)})
    base = os.environ.get("POLLINATIONS_BASE", "https://image.pollinations.ai/prompt/")
    req = urllib.request.Request(base + urllib.parse.quote(prompt) + "?" + q)
    tok = os.environ.get("POLLINATIONS_TOKEN")
    if tok:
        req.add_header("Authorization", "Bearer " + tok)
    with urllib.request.urlopen(req, timeout=180) as r:
        return r.read()


def normalize(raw):
    """Horde hands back WebP; the site wants JPEG."""
    if raw[:2] == b"\xff\xd8":
        return raw
    try:
        from PIL import Image
    except ImportError:
        return raw
    import io
    im = Image.open(io.BytesIO(raw)).convert("RGB")
    buf = io.BytesIO(); im.save(buf, "JPEG", quality=94)
    return buf.getvalue()


def dewatermark(raw, w, h):
    """Crop the bottom strip pollinations burns in, then resample back."""
    try:
        from PIL import Image
    except ImportError:
        print("   (Pillow missing - watermark left in)")
        return raw
    import io
    im = Image.open(io.BytesIO(raw)).convert("RGB")
    W0, H0 = im.size
    im = im.crop((0, 0, W0, H0 - max(1, int(H0 * 0.075)))).resize((w, h), Image.LANCZOS)
    buf = io.BytesIO(); im.save(buf, "JPEG", quality=92)
    return buf.getvalue()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--provider", choices=["horde", "pollinations"], default="horde")
    ap.add_argument("--only", default="")
    ap.add_argument("--pony", action="store_true", help="Pony/Illustrious models + score tags")
    ap.add_argument("--dry", action="store_true")
    ap.add_argument("--force", action="store_true")
    ap.add_argument("--no-trim", action="store_true", help="keep pollinations watermark")
    a = ap.parse_args()

    OUT.mkdir(parents=True, exist_ok=True)
    w, h = int(os.environ.get("W", 448)), int(os.environ.get("H", 640))
    fetch = horde if a.provider == "horde" else pollinations
    todo = [k for k in PROMPTS if a.only in k]
    done = 0

    for mid in todo:
        if STOP.exists() and not a.force:
            print("halted by", STOP.name, "- rm it to continue"); break
        out = OUT / f"{mid}.jpg"
        if out.exists() and out.stat().st_size > 5000 and not a.force:
            print("skip", mid); continue
        if a.dry:
            print("---", mid); print(PROMPTS[mid]); continue
        for attempt in range(6):
            try:
                raw = fetch(PROMPTS[mid], w, h, a.pony)
                if a.provider == "pollinations" and not a.no_trim:
                    raw = dewatermark(raw, w, h)
                raw = normalize(raw)
                if raw[:2] != b"\xff\xd8":
                    print("  bad payload", mid, raw[:60]); time.sleep(5); continue
                out.write_bytes(raw); print("ok", mid, len(raw) // 1024, "KB"); done += 1
                break
            except urllib.error.HTTPError as e:
                msg = e.read()[:240].decode(errors="replace")
                print("  ", mid, e.code, msg)
                if e.code == 403 and "kudos" in msg.lower():
                    print("   -> over kudos budget, retrying at 448x576 / 14 steps")
                    w, h, _ = 448, 576, os.environ.__setitem__("STEPS", "14")
                    time.sleep(5); continue
                if e.code in (429, 503, 502):
                    time.sleep(25 * (attempt + 1)); continue
                break
            except Exception as e:
                print("  ", mid, e); time.sleep(10)
        time.sleep(4 if a.provider == "horde" else 7)

    if not a.dry:
        print(f"\n{done} new, {len(list(OUT.glob('b_*_[1-4].jpg')))} gallery files in site/img")


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        print("\ninterrupted - progress saved")
