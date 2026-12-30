#!/usr/bin/env bash
# Рисует public/og/{en,ru}.png из card.html и значки сайта из icon.png (значок
# приложения). Нужны Google Chrome и `npm ci`. Повторять, когда сменились
# снимок чтения, заголовок или значок.
set -euo pipefail
cd "$(dirname "$0")"
chrome="${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}"
profile="$(mktemp -d)"
trap 'rm -rf "$profile"' EXIT
for lang in en ru; do
  "$chrome" --headless=new --disable-gpu --hide-scrollbars \
    --allow-file-access-from-files --user-data-dir="$profile" \
    --window-size=1200,630 --virtual-time-budget=3000 \
    --screenshot="$PWD/../public/og/$lang.png" "file://$PWD/card.html#$lang"
done
node --input-type=module <<'JS'
import sharp from 'sharp';
const mask = Buffer.from('<svg width="1024" height="1024"><rect width="1024" height="1024" rx="230"/></svg>');
const icon = await sharp('icon.png').resize(1024).ensureAlpha().composite([{ input: mask, blend: 'dest-in' }]).png().toBuffer();
await sharp(icon).resize(96).png().toFile('../public/favicon.png');
await sharp('icon.png').resize(180).png().toFile('../public/apple-touch-icon.png');
for (const lang of ['en', 'ru']) {
  const file = `../public/og/${lang}.png`;
  await sharp(await sharp(file).png({ palette: true, quality: 90 }).toBuffer()).toFile(file);
}
JS
