#!/bin/bash
#
# 基于 P3TERX/Actions-OpenWrt 模板改造
# File name: diy-part2.sh
# Description: RTL9617C OpenWrt DIY script part 2（在 .config 加载之后运行，cwd = openwrt 根目录）
#
#   1) 时区 Asia/Shanghai (CST-8)
#   2) 校验 files/www/iptv.m3u8 是否被带入（只校验，不生成）
#   3) 修复 iStore 依赖：libuci-lua -> luci-lua-runtime
#

set -euo pipefail

echo "=========================================="
echo "默认值定制：时区 (diy-part2.sh)"
echo "=========================================="

CFG="package/base-files/files/bin/config_generate"

if [ -f "$CFG" ]; then
  sed -i "s/option timezone.*/option timezone 'CST-8'/" "$CFG"
  sed -i "s/option zonename.*/option zonename 'Asia\/Shanghai'/" "$CFG"
  echo "✅ config_generate 默认时区 -> CST-8 / Asia/Shanghai"
else
  echo "::warning::未找到 $CFG，跳过默认值修改"
fi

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

# ---------------------------------------------------------
# 3. 修复 iStore 依赖（新版 ImmortalWrt 已移除 libuci-lua）
#    luci-lua-runtime 提供同款 luasrc/model/uci.lua，可替代
# ---------------------------------------------------------
echo "------------------------------------------"
echo "修复 iStore 依赖"
echo "------------------------------------------"

STORE_MK="feeds/istore/luci/luci-app-store/Makefile"

if [ -f "$STORE_MK" ]; then
  echo "找到 iStore Makefile: $STORE_MK"
  echo "修改前: $(grep '^LUCI_DEPENDS' "$STORE_MK" || true)"
  if grep -q 'libuci-lua' "$STORE_MK"; then
    sed -i 's/+libuci-lua/+luci-lua-runtime/g' "$STORE_MK"
    echo "修改后: $(grep '^LUCI_DEPENDS' "$STORE_MK" || true)"
    echo "✅ 已修正 iStore 依赖: libuci-lua -> luci-lua-runtime"
  else
    echo "✅ iStore 依赖已是新版本，无需修改"
  fi
else
  echo "::error::未找到 $STORE_MK —— iStore feed 没有正确拉取！"
  echo "::error::请检查 diy-part1.sh 里是否添加了 src-git istore 那一段"
  echo "feeds 目录内容:"
  ls -la feeds/ 2>/dev/null || true
fi

echo "=========================================="
echo "diy-part2.sh 完成"
echo "=========================================="
