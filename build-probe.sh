#!/usr/bin/env bash
# Run in the same Codespace. Needs Probe.java next to this script.
set -euo pipefail
cd "$(dirname "$0")"
export ANDROID_HOME=$HOME/android
if [ ! -d "$ANDROID_HOME/build-tools/34.0.0" ]; then
  echo "== Installing Android SDK pieces"
  command -v javac >/dev/null || { sudo apt-get update -y; sudo apt-get install -y openjdk-17-jdk-headless; }
  sudo apt-get install -y unzip wget >/dev/null
  mkdir -p $ANDROID_HOME/cmdline-tools
  wget -q -O /tmp/cmdtools.zip https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip
  unzip -q -o /tmp/cmdtools.zip -d $ANDROID_HOME/cmdline-tools
  rm -rf $ANDROID_HOME/cmdline-tools/latest
  mv $ANDROID_HOME/cmdline-tools/cmdline-tools $ANDROID_HOME/cmdline-tools/latest
  yes | $ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager --licenses >/dev/null || true
  $ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager "platforms;android-34" "build-tools;34.0.0"
fi
AJAR=$ANDROID_HOME/platforms/android-34/android.jar
rm -rf pout && mkdir pout pdex
javac -source 11 -target 11 -cp "$AJAR" -d pout Probe.java
$ANDROID_HOME/build-tools/34.0.0/d8 --lib "$AJAR" --min-api 26 --output pdex pout/*.class
cp pdex/classes.dex probe.dex
echo "DONE -> $PWD/probe.dex"
ls -la probe.dex
