#!/usr/bin/env bash
# Run inside GitHub Codespaces. Put these 3 files in the same folder first:
#   - the original  *patches-4.7.0.mpp
#   - LiquidGlass.zip
#   - hook.py   (and this script)
set -euo pipefail
cd "$(dirname "$0")"
ROOT=$PWD
MPP=$(ls *.mpp | grep -v '^liquidglass-' | head -1)
echo "== Original patch: $MPP"
[ -f LiquidGlass.zip ] || { echo "LiquidGlass.zip missing"; exit 1; }

echo "== 1/6 Installing tools"
sudo apt-get update -y
sudo apt-get install -y smali unzip zip python3 wget
command -v javac >/dev/null || sudo apt-get install -y openjdk-17-jdk-headless

echo "== 2/6 Android SDK (android.jar + d8)"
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

echo "== 3/6 Compiling GboardLiquidGlass"
rm -rf work && mkdir work && cd work
unzip -q ../LiquidGlass.zip
mkdir out dexout
javac -source 11 -target 11 -cp "$AJAR" -d out LiquidGlass/src/dev/jason/gboardpatches/extension/frostedglass/GboardLiquidGlass.java
$D8 --lib "$AJAR" --min-api 31 --output dexout $(find out -name '*.class')

echo "== 4/6 Unpacking gboard-patches.rve and adding the class"
mkdir mpp && (cd mpp && unzip -q "$ROOT/$MPP" extensions/gboard-patches.rve)
baksmali d mpp/extensions/gboard-patches.rve -o smali_rve
baksmali d dexout/classes.dex -o smali_new
cp -r smali_new/. smali_rve/

echo "== 5/6 Adding the hook"
python3 "$ROOT/hook.py" smali_rve/dev/jason/gboardpatches/extension/frostedglass/GboardFrostedGlassLayerDrawable.smali

echo "== 6/6 Rebuilding .rve and .mpp"
smali a smali_rve -a 31 -o new.rve
mkdir -p stage/extensions && cp new.rve stage/extensions/gboard-patches.rve
OUT=$ROOT/liquidglass-patches-4.7.0.mpp
cp "$ROOT/$MPP" "$OUT"
(cd stage && zip -q -u "$OUT" extensions/gboard-patches.rve)
echo
echo "DONE ->  $OUT"
ls -la "$OUT"
