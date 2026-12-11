#!/system/bin/sh
# Redmi 10X 5G (atom): 扬声器路由和 CS35L41 保护 DSP。
# 默认 AIDL 音频 HAL 的 primary 模块只打开 PCM (card 0, device 0 = DL1), 不设置混音器。
# 以后换成带路由能力的 HAL 或 UCM 配置时去掉。
#
# 1. 打开 DL1 -> I2S3 路由
# 2. 有保护固件和本机校准时: 预加载 Protection 固件, 在 DSP 运行前写入校准,
#    声音经过 DSP, 增益同原厂 (18)
# 3. 否则直通 (不经过 DSP), 没有保护, 增益降到 12
#
# 校准来自原厂在 persist 分区留下的结果 (只读挂载, 不修改):
#   audio/cs35l41_cal.txt: status = 1, Impedance = 6.30, cal_r = 8816, ambient = 30, checksum = 8817

TM="/system/bin/tinymix -D 0"
CAL=/mnt/vendor/persist/audio/cs35l41_cal.txt
FW=/vendor/firmware/cs35l41-dsp1-spk-prot.wmfw
P="DSP1 Protection cd"
GAIN_DSP=18
GAIN_BYPASS=12

log() { echo "atom-audio-route: $*" > /dev/kmsg; }

for c in "I2S3_CH1 DL1_CH1" "I2S3_CH2 DL1_CH2"; do
    $TM "$c" 1
done

bypass() {
    log "直通 (不经过 DSP), 增益 $GAIN_BYPASS: $1"
    $TM "PCM Source" ASP
    $TM "Analog PCM Volume" $GAIN_BYPASS
    exit 0
}

# 十进制整数 -> tinymix 字节参数 (4 字节, 大端)
be32() { printf '%d %d %d %d' $(($1 >> 24 & 255)) $(($1 >> 16 & 255)) $(($1 >> 8 & 255)) $(($1 & 255)); }

# 取 "键 = 值" 中的整数值
field() { sed -n "s/.*$1 = \([0-9][0-9]*\).*/\1/p" "$CAL" </dev/null; }
status=; cal_r=; ambient=; checksum=
if [ -f "$CAL" ]; then
    status=$(field status); cal_r=$(field cal_r); ambient=$(field ambient); checksum=$(field checksum)
fi

# persist 只在这里用到: 读完就卸载, 之后 adb remount 等操作不会把它变成可写
if grep -q " /mnt/vendor/persist " /proc/mounts </dev/null; then
    umount /mnt/vendor/persist && log "已卸载 /mnt/vendor/persist" || log "卸载 /mnt/vendor/persist 失败"
fi

[ -f "$FW" ] || bypass "没有 $FW"
[ -n "$status$cal_r" ] || bypass "没有 $CAL"
log "校准文件: status=$status cal_r=$cal_r ambient=$ambient checksum=$checksum"

[ -n "$status" ] && [ -n "$cal_r" ] && [ -n "$ambient" ] && [ -n "$checksum" ] || bypass "校准文件格式不对"
[ "$status" = 1 ] || bypass "校准状态不是 1"
[ "$checksum" = $((cal_r + status)) ] || bypass "校验和不符"
# cal_r 8816 对应 6.30 欧; 只接受 4-10 欧左右的值
[ "$cal_r" -ge 5600 ] && [ "$cal_r" -le 14000 ] || bypass "cal_r 超出范围"

$TM "PCM Source" ASP
$TM "DSP1 Firmware" Protection
$TM "DSP1 Preload Switch" 1

# 预加载在工作队列里完成, 固件控件出现后才能写校准
i=0
until $TM "$P CAL_STATUS" >/dev/null 2>&1; do
    i=$((i + 1)); [ $i -ge 50 ] && bypass "10 秒内没有加载出保护固件"
    sleep 0.2
done

# DSP 还没运行: 写入只进缓存, 每次 DSP 开始运行时同步进 DSP。
# CAL_R 等控件在固件里没有读权限, tinymix 写完回读会报错, 所以不看它的退出码。
$TM "$P CAL_AMBIENT" $(be32 $ambient) >/dev/null 2>&1
$TM "$P CAL_R" $(be32 $cal_r) >/dev/null 2>&1
$TM "$P CAL_STATUS" $(be32 $status) >/dev/null 2>&1
$TM "$P CAL_CHECKSUM" $(be32 $checksum) >/dev/null 2>&1

$TM "PCM Source" DSP
$TM "Analog PCM Volume" $GAIN_DSP
log "保护 DSP 已启用, 校准 cal_r=$cal_r, 增益 $GAIN_DSP"
