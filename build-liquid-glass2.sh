#!/usr/bin/env bash
# Run inside the Codespace:  bash build-liquid-glass2.sh
# Needs next to it: the ORIGINAL *.mpp, LiquidGlass2.zip, hook2.py
set -euo pipefail
cd "$(dirname "$0")"
ROOT=$PWD
MPP=$(ls *.mpp | grep -v '^liquidglass' | head -1)
echo "== Original patch: $MPP"
[ -f LiquidGlass2.zip ] || { echo "LiquidGlass2.zip missing"; exit 1; }
[ -f hook2.py ] || { echo "hook2.py missing"; exit 1; }

echo "== 1/7 Tools"
command -v javac >/dev/null || { sudo apt-get update -y; sudo apt-get install -y openjdk-17-jdk-headless; }
sudo apt-get install -y smali unzip zip python3 wget >/dev/null 2>&1 || true
command -v baksmali >/dev/null || { echo "baksmali missing"; exit 1; }

echo "== 2/7 Android SDK"
export ANDROID_HOME=$HOME/android
if [ ! -d "$ANDROID_HOME/build-tools/34.0.0" ]; then
  mkdir -p $ANDROID_HOME/cmdline-tools
  wget -q -O /tmp/cmdtools.zip https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip
  unzip -q -o /tmp/cmdtools.zip -d $ANDROID_HOME/cmdline-tools
  rm -rf $ANDROID_HOME/cmdline-tools/latest
  mv $ANDROID_HOME/cmdline-tools/cmdline-tools $ANDROID_HOME/cmdline-tools/latest
  yes | $ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager --licenses >/dev/null || true
  $ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager "platforms;android-34" "build-tools;34.0.0"
fi
AJAR=$ANDROID_HOME/platforms/android-34/android.jar
D8=$ANDROID_HOME/build-tools/34.0.0/d8

echo "== 3/7 Compiling liquid glass classes"
rm -rf work2 && mkdir work2 && cd work2
unzip -q ../LiquidGlass2.zip -d kit
mkdir out ours stubcp dexout
javac -XDstringConcat=inline -source 11 -target 11 -Xlint:-options -cp "$AJAR" -d out \
      $(find kit/stubs kit/src -name '*.java')
# keep ONLY our own new classes; the stubs stand in for classes that already exist in the patch
(cd out && find . -name 'GboardLiquid*.class') | while read -r f; do
  mkdir -p "ours/$(dirname "$f")"; cp "out/$f" "ours/$f"
done
(cd out && find . \( -name 'GboardFrostedGlassShape.class' -o -name 'GboardFrostedGlassSettingsRuntime.class' \)) | while read -r f; do
  mkdir -p "stubcp/$(dirname "$f")"; cp "out/$f" "stubcp/$f"
done
echo "classes: $(find ours -name '*.class' | wc -l)"
$D8 --lib "$AJAR" --classpath stubcp --min-api 31 --output dexout $(find ours -name '*.class')

echo "== 4/7 Unpacking the runtime dex"
mkdir mpp && (cd mpp && unzip -q "$ROOT/$MPP" extensions/gboard-patches.rve)
baksmali d mpp/extensions/gboard-patches.rve -o smali_rve
baksmali d dexout/classes.dex -o smali_new
cp -r smali_new/. smali_rve/
ls smali_rve/dev/jason/gboardpatches/extension/frostedglass/ | grep -c GboardLiquid | xargs echo "new smali files:"

echo "== 5/7 Adding the hooks"
python3 "$ROOT/hook2.py" smali_rve

echo "== 6/7 Rebuilding the runtime dex"
smali a smali_rve -a 31 -o new.rve

echo "== 7/7 Rebuilding the .mpp"
mkdir -p stage/extensions && cp new.rve stage/extensions/gboard-patches.rve
OUT=$ROOT/liquidglass2-patches-4.7.0.mpp
cp "$ROOT/$MPP" "$OUT"
(cd stage && zip -q -u "$OUT" extensions/gboard-patches.rve)
echo
echo "DONE ->  $OUT"
ls -la "$OUT"
