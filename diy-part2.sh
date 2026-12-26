#!/bin/bash
# diy-part2.sh —— 默认值定制：时区（cwd = ZWRT 源码根，.config 已生成）
#   config_generate 默认值 + uci-defaults 兜底 + zoneinfo-asia；不改 WiFi / 加密 / VERSION_NUMBER
#   （ZWRT 的无线栈与内核由 target 决定，三套无线栈统一写死反而破坏默认配置）。

set -uo pipefail

echo "=========================================="
echo "默认值定制：时区 / 时区数据库 (diy-part2.sh)"
echo "=========================================="

FW_AUTHOR="${FW_AUTHOR:-qwe}"
echo "构建者标识: $FW_AUTHOR（仅写入 Release 说明，不改 VERSION_NUMBER）"

# 1. config_generate 默认值（首次开机生成的 /etc/config/system）
CFG="package/base-files/files/bin/config_generate"
if [ -f "$CFG" ]; then
  # 兼容两种写法：option timezone 行与 uci set 调用
  sed -i "s/option timezone .*/option timezone 'CST-8'/" "$CFG"
  sed -i "s/option zonename .*/option zonename 'Asia\/Shanghai'/" "$CFG"
  sed -i "s|set system@system\[-1\].timezone='GMT0'|set system.@system[-1].timezone='CST-8'|" "$CFG"
  if grep -q "CST-8" "$CFG"; then
    echo "✅ config_generate 默认时区 -> CST-8 / Asia/Shanghai"
  else
    echo "::warning::config_generate 未匹配到时区行，跳过默认值修改（运行期仍由 uci-defaults 兜底）"
  fi
else
  echo "::warning::未找到 $CFG，跳过默认值修改"
fi

# 2. uci-defaults：保留旧配置升级时也强制刷成中国时区
mkdir -p files/etc/uci-defaults
cat > files/etc/uci-defaults/99-timezone-cn <<'EOF'
#!/bin/sh
uci -q batch <<'UCI'
set system.@system[0].zonename='Asia/Shanghai'
set system.@system[0].timezone='CST-8'
commit system
UCI
exit 0
EOF
chmod +x files/etc/uci-defaults/99-timezone-cn
echo "✅ uci-defaults 时区脚本已写入"

# 3. 亚洲时区数据库（LuCI 显示与切换时区需要）
if [ -f .config ]; then
  sed -i '/^CONFIG_PACKAGE_zoneinfo-asia=/d; /^# CONFIG_PACKAGE_zoneinfo-asia is not set/d' .config
  echo "CONFIG_PACKAGE_zoneinfo-asia=y" >> .config
  echo "✅ zoneinfo-asia 已加入 .config"
fi

echo "✅ diy-part2.sh 完成"
exit 0
