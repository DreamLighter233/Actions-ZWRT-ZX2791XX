#!/bin/bash
# ================================================================
# diy-part1.sh —— 可选插件 / 本地包注入（cwd = ZWRT 源码根）
#
#   运行时机：feeds update/install 之后、生成 .config 之前。
#   与 758x 的 diy-part1.sh 对应：包「放进来」由本脚本负责，
#   「编不编」由 configs/optional-packages.config 与配置文件里的
#   CONFIG_PACKAGE_xxx=y 决定 —— 两处必须一起改，否则 defconfig
#   会把 =y 静默剔除（只改脚本）或白拷一个包（只改配置）。
#
#   本仓库默认不带第三方包：ZWRT 源码树 + feeds.conf.default 已覆盖
#   全部所需软件包。需要额外插件时：
#     a) 把标准 OpenWrt 包目录（内含 Makefile）放进本仓库 packages/<包名>/
#     b) 或在下方「可选插件拉取」区追加 git clone / cp 到 package/zwrt-custom/
# ================================================================

set -uo pipefail

echo "=========================================="
echo "可选插件 / 本地包注入 (diy-part1.sh)"
echo "=========================================="

# 本 CI 仓库根目录（脚本随 checkout 一起下来，workflow 用绝对路径调用）
REPO_DIR="$(cd "$(dirname "$0")" && pwd)"
PKG_SRC="$REPO_DIR/packages"
DST="package/zwrt-custom"

# ---------------------------------------------------------
# 1) 本地包：packages/<包名>/（各自必须带 Makefile）
# ---------------------------------------------------------
if [ -d "$PKG_SRC" ]; then
  PKGS=()
  for d in "$PKG_SRC"/*/; do
    [ -d "$d" ] || continue
    [ -f "${d}Makefile" ] || { echo "::warning::$(basename "$d") 缺 Makefile，不是有效 OpenWrt 包目录，跳过"; continue; }
    PKGS+=("$(basename "$d")")
  done

  if [ "${#PKGS[@]}" -eq 0 ]; then
    echo "ℹ packages/ 下没有可用包，跳过本地包注入"
  else
    mkdir -p "$DST"
    N=0
    for p in "${PKGS[@]}"; do
      rm -rf "$DST/$p"
      cp -r "$PKG_SRC/$p" "$DST/$p"
      echo "✅ 注入本地包: $p"
      N=$((N + 1))
    done

    # 重建包索引，让 tmp/.packageinfo 认识这些符号；失败只 warning，
    # 由后续 defconfig + validate-config.sh 点名缺失符号。
    if ! make prepare-tmpinfo V=s > /tmp/prepare-tmpinfo.log 2>&1; then
      echo "::warning::make prepare-tmpinfo 失败，本地包可能识别不到（尾部日志如下）"
      tail -30 /tmp/prepare-tmpinfo.log || true
    else
      echo "✅ 已重建包索引（make prepare-tmpinfo），共注入 ${N} 个本地包"
    fi

    for p in "${PKGS[@]}"; do
      if ! grep -q "^Package: $p\$" tmp/.packageinfo 2>/dev/null; then
        echo "::warning::tmp/.packageinfo 里没有 Package: $p —— 即使 config 写 =y 也会被 defconfig 剔除"
      fi
    done
  fi
else
  echo "ℹ 无 packages/ 目录，跳过本地包注入（仅使用 ZWRT 源码树与 feeds 内建包）"
fi

# ---------------------------------------------------------
# 2) 可选插件拉取（按需启用）
#    示例：
#      git clone --depth=1 https://github.com/<owner>/<repo> /tmp/x
#      cp -r /tmp/x/<pkg> "$DST/<pkg>"
#      rm -rf /tmp/x && make prepare-tmpinfo V=s
#    拉完记得在 configs/optional-packages.config 里把对应包
#    从 "# ... is not set" 改成 "=y"（或直接用 optional_packages 输入）。
# ---------------------------------------------------------
echo "✅ diy-part1.sh 完成"
exit 0
