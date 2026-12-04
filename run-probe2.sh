#!/system/bin/sh
# Run as root:  su -c 'sh /sdcard/Download/run-probe2.sh'
OUT=/sdcard/Download/probe-output3.txt
sleep 10
P=$(dumpsys window | grep -m1 mCurrentFocus | sed 's/.* \([A-Za-z0-9_.]*\)\/.*/\1/')
U=$(stat -c %u /data/data/$P 2>/dev/null)
[ -z "$U" ] && U=-1
echo "focus pkg=$P uid=$U" > $OUT
cp /sdcard/Download/probe.dex /data/local/tmp/probe.dex
chmod 644 /data/local/tmp/probe.dex
CLASSPATH=/data/local/tmp/probe.dex app_process /system/bin Probe $U >> $OUT 2>&1
echo "done"
