#!/bin/bash
#
# 基于 P3TERX/Actions-OpenWrt 模板改造
# File name: diy-part2.sh
# Description: RTL9617C OpenWrt DIY script part 2（在 .config 加载之后运行，cwd = openwrt 根目录）
#
#   1) 时区 Asia/Shanghai (CST-8)
#   2) 校验 files/www/iptv.m3u8 是否被带入（只校验，不生成）
#   3) 修正 iStore 依赖：luci-app-store 的 libuci-lua 换成 luci-lua-runtime
#      （taskd 的 script-utils 必须保留：taskd.sh 里调用了 script 命令，源码树里也有该包）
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
# 3. 处理 iStore 依赖链
#    - luci-app-store: libuci-lua -> luci-lua-runtime
#      （iStore 的 Lua 代码用的是 luci.model.uci / nixio，由 luci-lua-runtime 提供；
#        新版 luci.mk 本来也会自动加这个依赖）
#    - taskd: 保留 +script-utils（taskd.sh 里执行了 `script -efqc ...`，
#      而 package/utils/util-linux 仍然提供 script-utils 包）
# ---------------------------------------------------------
echo "------------------------------------------"
echo "处理 iStore 依赖链"
echo "------------------------------------------"

STORE_MK="feeds/istore/luci/luci-app-store/Makefile"
TASKD_MK="feeds/istore/luci/taskd/Makefile"

if [ -f "$STORE_MK" ]; then
  echo "修改前 luci-app-store: $(grep '^LUCI_DEPENDS' "$STORE_MK" || true)"
  sed -i 's/+libuci-lua/+luci-lua-runtime/g' "$STORE_MK"
  echo "修改后 luci-app-store: $(grep '^LUCI_DEPENDS' "$STORE_MK" || true)"
  echo "✅ luci-app-store 依赖已修正"
else
  echo "::error::未找到 $STORE_MK —— iStore feed 没有正确拉取！"
fi

if [ -f "$TASKD_MK" ]; then
  echo "✅ taskd 依赖（保留 script-utils，不做修改）: $(grep '^[[:space:]]*DEPENDS' "$TASKD_MK" || true)"
else
  echo "::error::未找到 $TASKD_MK —— iStore feed 没有正确拉取！"
fi

echo "=========================================="
echo "diy-part2.sh 完成"
echo "=========================================="
