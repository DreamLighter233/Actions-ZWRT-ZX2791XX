# ZWRT GitHub Actions 编译流程

为 ZWRT（ZTE ZX279133 / ZX279132，subtarget `zx279133`）构建的完整 GitHub Actions 编译流程。
源码来源：[fxfall/ZWRT](https://github.com/fxfall/ZWRT)（upstream）。

## 目录结构

```text
.github/workflows/
  build-zwrt.yml          单机型构建（对应 758x 的 build-ponwrt.yml）
  Build-ZWRT-all.yml      批量构建：矩阵 + 聚合发布单一 Release（对应 Build-PonWrt-all.yml）
  warm-cache.yml          预热 / 保活工具链缓存（对应 warm-cache.yml）
  cache-keepalive.yml     缓存保活：每 3 天真恢复一次（对应 cache-keepalive.yml）
  cache-clean.yml         缓存清理：rollover / backup / prefix / all / runs（对应 cache-clean.yml）
scripts/
  zwrt-cache.sh           整体构建缓存助手（key / prepare / freeze / rollover / pack / unpack / status）
  cache-roll.jq           gh cache list JSON → 该删的旧代（分组规则与 zwrt-cache.sh 一致）
  defconfig.sh            唯一一次 make defconfig（不吞退出码）
  validate-config.sh      defconfig 之后的闭环校验（机型 / 关键包 / DEVICE_PACKAGES / WiFi / 主题 / 可选包）
  stamp-firmware.sh       sysupgrade 文件名加时间戳 + 同步 profiles.json / sha256sums
  prepare-build-host.sh   host 侧 Go / BPF / Python 预编译加速（prebuilt_host=true）
  prepare-rust.sh         host 侧 Rust 用 rustup 替代源码自举
  rust-prebuilt.mk        新 Rust 布局：用预编译 Rust 覆盖 HostBuild
  ensure-rust-links.sh    编译前复核 CARGO / rustc 入口，缺则补软链接
  patch-cargo-offline.sh  摘掉 cargo 的 --frozen/--offline（留 --locked）
configs/
  chip-map.txt            <profile> <chip> <wifi_stack> 单一数据源（37 个机型）
  profiles.txt            全量机型清单（37 个）
  profiles-wifi6.txt / profiles-wifi7.txt / profiles-nowifi.txt   WiFi 分组清单（18 / 4 / 15）
  extra-wifi6.config / extra-wifi7-ath12k.config / extra-wifi7-mt7996.config / extra-nowifi.config
                          分组 diffconfig（含 WIFI_FORCE 区块）
  optional-packages.config  可选包 diffconfig（默认 =y 的 6 个 LuCI 插件 + 注释掉的可选项）
  optional-packages.txt     optional_packages 输入的白名单
diy-part1.sh              可选插件 / 本地包注入（packages/<包名>/ → package/zwrt-custom/）
diy-part2.sh              时区定制（config_generate 默认值 + uci-defaults + zoneinfo-asia）
```

## 使用顺序

1. **先预热缓存**（首次 / 换分支 / 换 host 模式时）：`Actions → Warm Build Cache (ZWRT) → Run workflow`
   - `source`、`branch`、`prebuilt_host` 三项必须和后面 build 的输入**完全一致**，否则算出来的缓存前缀对不上；
   - 只想省时间可以选「预编译」；要与默认构建完全一致的缓存就用「预编译」这一档。
2. **单机型编译**：`Build ZWRT (ZTE ZX279133)`，选 `source` / `branch` / `profile` 等。
3. **批量编译**：`Actions Build ZWRT ALL (ZTE ZX279133)`，`profiles` 留空或填 `all` = 全部 37 个机型，
   也可填 `zte_g7615v2,zte_f7615tv3` 只编指定机型。结果聚合到同一个 Release（tag：`zwrt-batch-<分支>`）。
4. 日常维护：`cache-keepalive`（每 3 天自动，保活 actions/cache）、`cache-clean`（每周一自动 rollover，或手动选择模式）。



## 配置体系

```text
可复现的 .config 来源（都在 make defconfig 之前写入 .config，由 defconfig 展开一次）：
  1. 3 行最小配置   CONFIG_TARGET_zte=y
                    CONFIG_TARGET_zte_zx279133=y
                    CONFIG_TARGET_zte_zx279133_DEVICE_<profile>=y
  2. 分组 diffconfig configs/extra-{wifi6,wifi7-ath12k,wifi7-mt7996,nowifi}.config
                    wifi6 / wifi7 的 # WIFI_FORCE_BEGIN ~ END 区块会被无条件补齐
  3. 可选包         configs/optional-packages.config（=y 决定编译；可选机型专属包不在此写）
  4. 主题 / 插件    theme 与 optional_packages 输入在最后 set_sym 覆盖
  5. diy-part2.sh   时区（config_generate 默认值 + files/etc/uci-defaults/99-timezone-cn + zoneinfo-asia）
```

`diy-part1.sh` 只做「把包放进来」：本仓库默认不带第三方包，把标准 OpenWrt 包目录放到
`packages/<包名>/`（含 `Makefile`）即会被拷到 `package/zwrt-custom/`，并执行
`make prepare-tmpinfo` 重建索引；是否编译仍由 `package_config` / `optional_packages` 决定。

## 机型表（`configs/chip-map.txt`）

| profile | chip | wifi_stack | 分组 |
| --- | --- | --- | --- |
| `cmcc_fxm6000` | zx279133 | mt76 | wifi6 |
| `cmdc_dcmg150` | zx279133 | mt76 | wifi6 |
| `cmdc_hx5-9salite` | zx279133 | none | nowifi |
| `cmdc_hx5-fm1pro` | zx279132 | mt76 | wifi6 |
| `skyworth_sk-d840l` | zx279133 | none | nowifi |
| `skyworth_sk-d840n` | zx279133 | none | nowifi |
| `skyworth_sk-d841n` | zx279133 | none | nowifi |
| `skyworth_sk-d847n` | zx279133 | mt76 | wifi6 |
| `skyworth_sk-d849l` | zx279133 | mt76 | wifi6 |
| `skyworth_sk-d849n-cu` | zx279133 | none | nowifi |
| `star_sg350h` | zx279133 | none | nowifi |
| `star_sg651h` | zx279133 | none | nowifi |
| `star_sg659hz` | zx279133 | mt76 | wifi6 |
| `zte_f7005mv3` | zx279133 | none | nowifi |
| `zte_f7005tv3` | zx279133 | none | nowifi |
| `zte_f7015mv3` | zx279133 | none | nowifi |
| `zte_f7015tv3` | zx279133 | none | nowifi |
| `zte_f7015uv3b` | zx279133 | none | nowifi |
| `zte_f7615mv3` | zx279133 | mt76 | wifi6 |
| `zte_f7615mv30` | zx279133 | mt76 | wifi6 |
| `zte_f7615tv3` | zx279133 | mt76 | wifi6 |
| `zte_f7615uv3b` | zx279133 | mt76 | wifi6 |
| `zte_g100` | zx279132 | none | nowifi |
| `zte_g100p-17n3-256m` | zx279133 | mt7996e | wifi7 |
| `zte_g100s-17n3` | zx279133 | mt7996e | wifi7 |
| `zte_g1615-cmcc` | zx279133 | mt76 | wifi6 |
| `zte_g7606v6` | zx279133 | mt76 | wifi6 |
| `zte_g7611v2` | zx279133 | mt76 | wifi6 |
| `zte_g7615` | zx279132 | mt76 | wifi6 |
| `zte_g7615a` | zx279132 | mt76 | wifi6 |
| `zte_g7615av5` | zx279133 | mt76 | wifi6 |
| `zte_g7615v2` | zx279133 | mt76 | wifi6 |
| `zte_g7715v5` | zx279133 | ath12k | wifi7 |
| `zte_hx5_fm1pro` | zx279132 | mt76 | wifi6 |
| `zte_zxslc-sr1010` | zx279133 | none | nowifi |
| `zte_zxslc-sr1010-max` | zx279133 | none | nowifi |
| `zte_zxslc-sr7420` | zx279133 | ath12k | wifi7 |

合计 37 个：`zx279133` 32 个 + `zx279132` 5 个；分组 wifi6 18 / wifi7 4 / nowifi 15。
其中 `skyworth_sk-d849l` 只在 `qwe-qaq/ZWRT`（`source=fork`、分支 `feat/sk-d849l`）里；
其余 36 个在 `fxfall/ZWRT:next` 中。分支里没有该机型时，`validate-config.sh` 对
`tmp/.targetinfo` 的硬校验会直接失败并在日志里列出可用 `Target-Profile`。

## 缓存规则

- **前缀**：`zwrt-<源站 slug>-<分支 slug>-zx279133-<prebuilt|source>`，只由源站 / 分支 / subtarget / host 模式决定，
  所以**同源同分支下所有机型、所有提交共用一条前缀**，`restore-keys: 前缀-` 永远能命中上一代。
- **key**：`前缀-<上游 40 位提交号>`；`-early` 后缀用于工具链一编完时的提前保存（同一 key 只能存一次）。
- **内容**：`.ccache` + `staging_dir/host*` + `staging_dir/tool*`（不缓存 `target-*`，那部分每轮重编）。
- **恢复后**：`zwrt-cache.sh prepare` 刷新非 target 戳并写 `tmp/.build`；`CACHE_EXACT=true` 时保留 tools/toolchain 的 compile 戳。
- **Release 备份**：`cache-backup` Release 下的 `<key>.tzst`（≤ 2 GiB），同前缀只留最新一份；`cache-clean` 的 `backup` 模式按 `-[0-9a-f]{40}.tzst` 剥前缀。
- **dl 缓存**：`zwrt-dl-<源站 slug>-<分支>-<YYYYWW>`，只在 `make download` 成功后才存。
- **轮换**：`rollover`（build 收尾 / 批量 / 预热都做一次）与 `cache-clean` 默认模式都走 `cache-roll.jq`：
  剥 `-early` → 剥 40 位 sha → 剥 6 位周号分组，组内优先保留非 `-early` 正式 key。

## 产物与发布规则

- 产物目录：`bin/targets/zte/zx279133/`（`*-initramfs.itb`、部分机型 `*-squashfs-sysupgrade.bin`、`profiles.json`、`sha256sums`、`*.manifest`）。
- `FW_TS_NAME=true`：仅 `*-squashfs-sysupgrade*.bin` / `*.itb` 追加 `_YYYY-MM-DD_HHMMSS(Shanghai)`，同步 `profiles.json` 的 `name` / `sha256` 并重算 `sha256sums`；`initramfs.itb` 保持原名。
  仅产出 `initramfs.itb` 的机型（`IMAGES :=` 为空）不会改名，只输出 warning。
- 单机型：artifact `OpenWrt_firmware_zwrt-zx279133-<profile>-<host_mode>_<时间>`，Release tag `zwrt-zx279133-<profile>-<host_mode>-<分支>`（滚动更新，保留最近 10 个 tag）。
- 批量：每个机型一个 ZIP（内含完整固件目录）+ 平铺的 `*sysupgrade*`，聚合到 tag `zwrt-batch-<分支>`；`OpenWrt_firmware_ALL_<run_id>` 为总 artifact；`prune_release=true` 时发布前清理非白名单历史资产。
