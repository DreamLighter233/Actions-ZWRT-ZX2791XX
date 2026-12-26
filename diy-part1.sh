#!/bin/bash
# diy-part1.sh —— 本地包 / 可选插件注入（cwd = ZWRT 源码根；feeds 之后、生成 .config 之前）
#   把本仓库 packages/<包名>/ 拷进 package/zwrt-custom/ 并重建包索引；
#   要让包装进固件还需在 configs/optional-packages.config 里写 CONFIG_PACKAGE_<名>=y（两处必须一起改）。
#   额外插件可在第 2 节按示例 git clone / cp 进来。

set -uo pipefail

echo "=========================================="
echo "可选插件 / 本地包注入 (diy-part1.sh)"
echo "=========================================="

# 本 CI 仓库根目录（脚本随 checkout 一起下来，workflow 用绝对路径调用）
REPO_DIR="$(cd "$(dirname "$0")" && pwd)"
PKG_SRC="$REPO_DIR/packages"
DST="package/zwrt-custom"

# 1) 本地包：packages/<包名>/（各自必须带 Makefile）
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

# 重建包索引；失败只 warning，缺的符号由 defconfig + validate-config.sh 点名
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

# 2) 可选插件拉取（按需启用）：git clone → cp 进 package/zwrt-custom → make prepare-tmpinfo V=s，
#    并在 configs/optional-packages.config 里把对应项改成 =y（或直接用 optional_packages 输入）。
echo "✅ diy-part1.sh 完成"
exit 0
