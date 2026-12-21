#!/usr/bin/env bash
# Rebuilds the pictures in docs/images from the real app. Needs a Mac with
# Google Chrome and the Xcode command line tools.
set -euo pipefail
cd "$(dirname "$0")/.."
chrome="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
shots=$PWD/build/showcase
flutter test tool/showcase_test.dart

page() { # name, width, height, body
  cat > "$shots/$1.html" << HTML
<style>
  @font-face { font-family: Fredoka; src: url(../../assets/fonts/Fredoka.ttf); }
  * { box-sizing: border-box; margin: 0; }
  body { width: $2px; height: $3px; overflow: hidden; position: relative;
    font-family: Fredoka; color: #fff;
    background: radial-gradient(circle at 15% 10%, #7a3fd0, transparent 55%),
      radial-gradient(circle at 90% 95%, #ff5fa2, transparent 50%), #24124d; }
  .phone { border: 7px solid #120a26; border-radius: 30px; display: block;
    box-shadow: 0 18px 40px #0008; }
</style>$4
HTML
  # Chrome sometimes keeps running after it has saved the picture.
  rm -f "docs/images/$1.png"
  perl -e 'alarm 40; exec @ARGV' "$chrome" --headless --hide-scrollbars \
    --user-data-dir="$shots/chrome-$1" --allow-file-access-from-files \
    --window-size="$2,$3" --screenshot="$PWD/docs/images/$1.png" \
    "file://$shots/$1.html" > /dev/null 2>&1 || true
  test -s "docs/images/$1.png"
}

phones=""
i=0
for shot in toy_spinner toy_slime home_candy toy_musicBox toy_marbleRun; do
  read -r x y turn width <<< "$(echo "470 150 -9 190;620 95 -4 205;775 50 0 225;950 95 4 205;1090 150 9 190" | cut -d';' -f$((i + 1)))"
  layer=$((i < 3 ? i : 4 - i))
  phones+="<img class=phone src=$shot.png style='position:absolute;left:${x}px;top:${y}px;width:${width}px;transform:rotate(${turn}deg);z-index:$layer'>"
  i=$((i + 1))
done
page banner 1280 640 "<div style='position:absolute;left:56px;top:150px;width:390px'>
  <img src=../../docs/icon.png width=104 style='border-radius:24px'>
  <h1 style='font-size:82px;font-weight:700;line-height:1.15'>Zipplepop</h1>
  <p style='font-size:27px;line-height:1.35;opacity:.9'>A colorful pocketful of<br>satisfying fidgets</p></div>$phones"

wall=""
for look in candy:Candy bakery:Bakery retro:Retro comic:Comic stadium:Stadium plush:Plush \
  clay:Clay pastel:Pastel paper:Paper wood:Wood farm:Farm garden:Garden jungle:Jungle \
  west:Wild\ West pirate:Pirate ocean:Ocean ice:Ice castle:Castle neon:Glow space:Space \
  steam:Steampunk haunted:Haunted chalk:Chalkboard candle:Candlelight mono:Mono; do
  wall+="<figure style='text-align:center'><img class=phone src=gears_${look%%:*}.png style='width:152px;border-width:5px;border-radius:22px'><figcaption style='font-size:20px;margin-top:8px'>${look#*:}</figcaption></figure>"
done
page looks 1280 1580 "<div style='display:flex;flex-wrap:wrap;gap:18px 20px;justify-content:center;padding-top:28px'>$wall</div>"

swift tool/showcase.swift "$shots" docs/images/demo.gif
ls -lh docs/images
