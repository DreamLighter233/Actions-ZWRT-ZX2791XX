#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# defconfig.sh —— make defconfig 的唯一调用口
#   失败时落盘完整日志、打印尾部并 exit 1（避免管道吞掉退出码，让下游误报「检查 feeds」）；
#   成功时只打末尾 5 行，并汇总 WARNING（包被静默剔除的线索，只告警不失败）。
#   用法: bash scripts/defconfig.sh [openwrt_dir]
#   环境变量: DEFCONFIG_LOG / DEFCONFIG_TAIL / DEFCONFIG_FAIL_TAIL / DEFCONFIG_WARN_MAX

set -uo pipefail

OW="${1:-$PWD}"
cd "$OW" || { echo "::error::defconfig.sh: 无法进入 $OW"; exit 1; }

LOG="${DEFCONFIG_LOG:-/tmp/defconfig.log}"
TAIL_N="${DEFCONFIG_TAIL:-5}"
FAIL_TAIL_N="${DEFCONFIG_FAIL_TAIL:-60}"
WARN_MAX="${DEFCONFIG_WARN_MAX:-25}"

echo "===== make defconfig ====="

rc=0
make defconfig >"$LOG" 2>&1 || rc=$?

# 失败：把真正的原因留在 CI 日志里，而不是让后面那步去猜
if [ "$rc" -ne 0 ]; then
	echo "===== defconfig 失败（退出码 $rc），最后 $FAIL_TAIL_N 行 ====="
	tail -n "$FAIL_TAIL_N" "$LOG"
	echo "::error::make defconfig 失败（退出码 $rc）"
	echo "::error::常见根因，按出现频率排："
	echo "::error::  1) feeds 没 update/install，或 tmp/.config-package.in 生成失败"
	echo "::error::  2) package/zwrt-custom 下同名包两份（feeds 里已有一份时）"
	echo "::error::  3) 某个 Config.in 语法错（日志里搜 'Kconfig:' 或 'syntax error'）"
	echo "::error::  4) 磁盘满（前面 'Check space usage' 若已告警，先看那条）"
	echo "::error::完整日志：$LOG"
	exit 1
fi

tail -n "$TAIL_N" "$LOG"

# WARNING 只告警不失败（上游本身带无害项）；两类都表示「包被静默剔除」，
# 正是「config 写了 =y、编完却没这个菜单」的第一现场。
WARN_TOTAL="$(grep -c '^WARNING:' "$LOG" 2>/dev/null || true)"
WARN_TOTAL="${WARN_TOTAL:-0}"

if [ "$WARN_TOTAL" -gt 0 ]; then
	echo "------------------------------------------"
	echo "defconfig 报告了 $WARN_TOTAL 条 WARNING（相关包可能已被剔除）"

	# 上面 tail 已经打过的行不再重复；只在末尾 N 行之外的补齐
	# （GNU head -n -N = 去掉最后 N 行）
	REST="$(head -n "-$TAIL_N" "$LOG" 2>/dev/null | grep '^WARNING:' | head -n "$WARN_MAX" || true)"
	if [ -n "$REST" ]; then
		printf '%s\n' "$REST" | sed 's/^/  /'
		SHOWN=$(printf '%s\n' "$REST" | wc -l)
		[ "$WARN_TOTAL" -gt "$SHOWN" ] && \
			echo "  …另有 $((WARN_TOTAL - SHOWN)) 条（其中一部分可能已在上方末尾输出里）"
	else
		echo "  全部落在上方末尾 $TAIL_N 行内，向上翻即可"
	fi
	echo "------------------------------------------"
	echo "::warning::defconfig 有 $WARN_TOTAL 条 WARNING，依赖缺失的包会被静默剔除"
else
	echo "✅ defconfig 无 WARNING"
fi

echo "✅ make defconfig 完成"
exit 0
