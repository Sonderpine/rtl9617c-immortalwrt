#!/bin/bash
#
# 基于 P3TERX/Actions-OpenWrt 模板改造
# File name: diy-part2.sh
# Description: RTL9617C OpenWrt DIY script part 2（在 .config 加载之后运行，cwd = openwrt 根目录）
#
#   1) 时区 Asia/Shanghai (CST-8)
#   2) 校验 files/www/iptv.m3u8 是否被带入（只校验，不生成）
#
# 本仓库原则：**除下面这两项，其余全部保持 ponwrt 上游默认**。
#   - 不改默认 LAN 地址（上游 192.168.1.1）
#   - 不改主机名（上游 OpenWrt）
#   - 不改主题（ponwrt 用 ImmortalWrt 的 luci feeds，默认已是 argon）
#   - 不加固件版本后缀（保持上游 DISTRIB_DESCRIPTION 原样）
#
# 想改其中任何一项时，在对应位置显式加回改写逻辑即可。

set -euo pipefail

echo "=========================================="
echo "默认值定制：时区 (diy-part2.sh)"
echo "=========================================="

# ---------------------------------------------------------
# 1. 修改 config_generate 的默认值（首次开机生成的 /etc/config/system）
#   只动时区，LAN / 主机名等保持上游。
# ---------------------------------------------------------
CFG="package/base-files/files/bin/config_generate"

if [ -f "$CFG" ]; then
  sed -i "s/option timezone.*/option timezone 'CST-8'/" "$CFG"
  sed -i "s/option zonename.*/option zonename 'Asia\/Shanghai'/" "$CFG"
  echo "✅ config_generate 默认时区 -> CST-8 / Asia/Shanghai"
else
  echo "::warning::未找到 $CFG，跳过默认值修改"
fi

# ---------------------------------------------------------
# 2. 校验 IPTV 列表已随 files/ 带入
#    workflow 在上一步已执行 `mv files openwrt/files`，OpenWrt 构建系统会把
#    files/ 的内容原样覆盖进 rootfs。这里只做存在性与内容校验，出问题早报错。
#    → 最终固件里的路径：/www/iptv.m3u8
#    → 访问地址：http://192.168.1.1/iptv.m3u8
# ---------------------------------------------------------
IPTV="files/www/iptv.m3u8"

if [ -f "$IPTV" ]; then
  if head -n 1 "$IPTV" | grep -q '^#EXTM3U'; then
    echo "✅ IPTV 列表已带入: /www/iptv.m3u8 ($(grep -c '^#EXTINF' "$IPTV") 个频道, $(wc -c < "$IPTV") 字节)"
  else
    echo "::error::$IPTV 首行不是 #EXTM3U，文件可能损坏"
    exit 1
  fi
else
  echo "::warning::files/www/iptv.m3u8 不存在，固件将不含 IPTV 列表"
fi

echo "=========================================="
# ---------------------------------------------------------
# 修复 iStore 依赖：新版 ImmortalWrt 已移除 libuci-lua，
# 改用 luci-lua-runtime（提供同款 uci.lua），否则 iStore 会被 defconfig 剔除
# ---------------------------------------------------------
STORE_MK="feeds/istore/luci/luci-app-store/Makefile"
if [ -f "$STORE_MK" ]; then
  sed -i 's/+libuci-lua/+luci-lua-runtime/g' "$STORE_MK"
  echo "✅ 已修正 iStore 依赖: libuci-lua -> luci-lua-runtime"
else
  echo "::warning::未找到 $STORE_MK，请检查 diy-part1.sh 的 istore feed 是否添加成功"
fi
echo "diy-part2.sh 完成"
echo "=========================================="
# ---------------------------------------------------------
# 预置 OpenClash Meta 内核（刷机后不用再手动下载）
# ---------------------------------------------------------
if grep -q '^CONFIG_PACKAGE_luci-app-openclash=y' .config; then
  mkdir -p files/etc/openclash/core
  if [ ! -s files/etc/openclash/core/clash_meta ]; then
    echo "--- 下载 OpenClash Meta 内核 ---"
    if curl -fsSL --max-time 300 \
        "https://fastly.jsdelivr.net/gh/vernesong/OpenClash@core/master/meta/clash-linux-arm64.tar.gz" \
        -o /tmp/clash_meta.tar.gz; then
      tar -xzf /tmp/clash_meta.tar.gz -C /tmp
      mv -f /tmp/clash files/etc/openclash/core/clash_meta
      chmod 755 files/etc/openclash/core/clash_meta
      echo "✅ 内核已预置: $(du -h files/etc/openclash/core/clash_meta | cut -f1)"
    else
      echo "::warning::内核下载失败，刷机后需手动放入 /etc/openclash/core/clash_meta"
    fi
    rm -f /tmp/clash_meta.tar.gz /tmp/clash
  fi
fi
