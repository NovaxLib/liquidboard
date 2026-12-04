#!/usr/bin/env bash
# Run in the Codespace terminal:  bash decompile-frosted.sh
set -uo pipefail
cd "$(dirname "$0")"
ROOT=$PWD
MPP=$(ls *.mpp | grep -v '^liquidglass-' | head -1)
echo "== Patch file: $MPP"
command -v java >/dev/null || { sudo apt-get update -y; sudo apt-get install -y openjdk-17-jdk-headless; }
sudo apt-get install -y unzip zip curl >/dev/null 2>&1

echo "== 1/4 Extracting runtime dex"
rm -rf jd-work && mkdir jd-work && cd jd-work
unzip -q "$ROOT/$MPP" extensions/gboard-patches.rve
cp extensions/gboard-patches.rve runtime.dex

echo "== 2/4 Downloading jadx"
URL=$(curl -s https://api.github.com/repos/skylot/jadx/releases/latest | grep browser_download_url | grep -E 'jadx-[0-9.]+\.zip"' | head -1 | cut -d'"' -f4)
echo "$URL"
[ -n "$URL" ] || { echo "Could not find jadx download URL"; exit 1; }
curl -sL -o jadx.zip "$URL"
mkdir jadx && unzip -q jadx.zip -d jadx

echo "== 3/4 Decompiling (2-4 minutes)"
./jadx/bin/jadx -d out --no-res --no-debug-info -j 2 runtime.dex || true

echo "== 4/4 Packing frosted glass sources"
SRC=$(find out -type d -path '*dev/jason/gboardpatches/extension/frostedglass' | head -1)
echo "source dir: $SRC"
[ -n "$SRC" ] || { echo "frostedglass sources not found"; exit 1; }
(cd "$SRC/../../../../.." && zip -q -r "$ROOT/frosted-java-source.zip" dev/jason/gboardpatches/extension/frostedglass)
echo
echo "DONE -> $ROOT/frosted-java-source.zip"
ls -la "$ROOT/frosted-java-source.zip"
