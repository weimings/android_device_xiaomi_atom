#!/system/bin/sh
# bring-up: 把上一次启动的 pstore 日志保存到 /data/vendor/pstore (保留 5 份), 然后删除 pstore 记录。
# 控制台区里留着上一次主线内核的有效记录时, 本次启动的日志保存不下来; 删除记录后 ramoops 会清空该区域。
d=/data/vendor/pstore
mkdir -p $d
for i in 4 3 2 1; do
    [ -f $d/console.$i ] && mv $d/console.$i $d/console.$((i + 1))
    [ -f $d/pmsg.$i ] && mv $d/pmsg.$i $d/pmsg.$((i + 1))
done
[ -f /sys/fs/pstore/console-ramoops-0 ] && cp /sys/fs/pstore/console-ramoops-0 $d/console.1
[ -f /sys/fs/pstore/pmsg-ramoops-0 ] && cp /sys/fs/pstore/pmsg-ramoops-0 $d/pmsg.1
rm -f /sys/fs/pstore/*
