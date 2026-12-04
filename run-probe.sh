#!/data/data/com.termux/files/usr/bin/bash
# Run in Termux after downloading probe.dex to /sdcard/Download
su -c 'cp /sdcard/Download/probe.dex /data/local/tmp/probe.dex && chmod 644 /data/local/tmp/probe.dex && CLASSPATH=/data/local/tmp/probe.dex app_process /system/bin Probe' 2>&1 | tee /sdcard/Download/probe-output.txt
echo; echo "Saved: /sdcard/Download/probe-output.txt"
