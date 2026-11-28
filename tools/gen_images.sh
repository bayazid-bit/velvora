#!/usr/bin/env bash
# Generates character portraits (stylized, glamour magazine photoshoot, sultry expression, mature adult features) into site/img via the free Pollinations image service.
cd "$(dirname "$0")/.."
mkdir -p site/img
gen() { # id seed prompt
  [ -s "site/img/$1.jpg" ] && { echo "skip $1"; return; }
  local p; p=$(python3 -c "import urllib.parse,sys;print(urllib.parse.quote(sys.argv[1]))" "$3, upper body portrait, cinematic neon lighting, aesthetic, highly detailed, glamour magazine photoshoot, sultry expression, mature adult features")
  curl -sL -m 180 -o "site/img/$1.jpg" "https://image.pollinations.ai/prompt/$p?width=640&height=896&nologo=true&seed=$2"
  if python3 tools/isimg.py "site/img/$1.jpg"; then echo "ok $1"; else echo "FAILED $1"; rm -f "site/img/$1.jpg"; fi
  sleep 4
}
gen b_luna 11 "gentle beautiful woman 24 years old, long lavender hair, soft smile, starry night sky background, cozy sweater"
gen b_kai 12 "handsome friendly man 25 years old, messy brown hair, warm grin, casual hoodie, city rooftop at dusk"
gen b_sera 13 "confident elegant woman 27 years old, wavy dark red hair, teasing smile, black silk lingerie set with an open robe, moody pink bedroom lighting"
gen b_dante 14 "brooding handsome man 29 years old, dark hair, stubble, intense eyes, black leather jacket, dark rainy street, orange glow"
gen b_mika 15 "cute energetic woman 22 years old, pastel blue hair, gaming headset, neon bedroom, anime style"
gen b_vex 16 "wise distinguished professor 45 years old, grey streaked hair, glasses, tweed jacket, warm library"
gen b_valen 17 "powerful stylish businesswoman 31 years old, sleek bob hair, unbuttoned silk blouse and pencil skirt, stockings, office at night"
gen b_ren 18 "tattooed charming bartender man 28 years old, open shirt showing chest and tattoos, smirk, neon bar background"
gen b_aria 19 "shy sweet girl next door woman 23 years old, freckles, soft brown hair, off-the-shoulder knit sweater and shorts, golden hour"
gen b_nyx 20 "mysterious gothic vampire countess woman 30 years old appearance, pale skin, long black hair, sheer crimson velvet gown with a plunging neckline, candlelit castle"
echo "Now deploy: npx firebase-tools deploy --only hosting --project velvora-101ed"
