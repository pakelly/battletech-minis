#!/bin/bash
# Download all Sarna.net mech images locally so the app doesn't hotlink.
# Naming: local files use imageFile (sanitized) but with URL-encoded spaces removed
# and deduped by imageUrl.
set -u
cd "$(dirname "$0")"

UA="Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Safari/537.36"
OUTDIR="images"
mkdir -p "$OUTDIR"

# Generate a download manifest: one URL + desired local filename per line (tab-separated)
# Dedupe by imageUrl, prefer the first mech's imageFile as the local name.
node -e '
const d = require("./data.json");
const mechs = d.mechs;
const sarna = mechs.filter(m => (m.imageUrl||"").includes("sarna"));
// Dedupe by imageUrl
const byUrl = new Map();
for (const m of sarna) {
  if (!byUrl.has(m.imageUrl)) byUrl.set(m.imageUrl, m);
}
let out = [];
for (const [url, m] of byUrl) {
  // Sanitize imageFile -> filesystem-safe name, keep .jpg/.png ext
  let fname = (m.imageFile || url.split("/").pop() || "image.jpg")
    .replace(/[^a-zA-Z0-9._-]/g, "_");
  // ensure extension
  if (!/\.(jpg|jpeg|png|gif|webp)$/i.test(fname)) fname += ".jpg";
  out.push(url + "\t" + fname);
}
console.log(out.join("\n"));
' > /tmp/minis-manifest.tsv

TOTAL=$(wc -l < /tmp/minis-manifest.tsv)
echo "Unique images to download: $TOTAL"
echo ""

# Download each with curl, skipping existing files
COUNT=0
FAIL=0
while IFS=$'\t' read -r url fname; do
  [ -z "$url" ] && continue
  dest="$OUTDIR/$fname"
  if [ -f "$dest" ] && [ -s "$dest" ]; then
    echo "[skip] $fname (exists)"
    continue
  fi
  code=$(curl -sS -o "$dest" -w "%{http_code}" --max-time 40 -A "$UA" -L "$url" 2>/dev/null)
  if [ "$code" = "200" ] && [ -s "$dest" ]; then
    COUNT=$((COUNT+1))
    echo "[ok] $fname ($code)"
  else
    rm -f "$dest"
    FAIL=$((FAIL+1))
    echo "[FAIL] $fname ($code) $url"
  fi
  # be polite — small delay
  sleep 0.3
done < /tmp/minis-manifest.tsv

echo ""
echo "Done. Downloaded: $COUNT, Failed: $FAIL, Total unique: $TOTAL"