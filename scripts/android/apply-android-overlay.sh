#!/usr/bin/env bash
# 把 ui79 已验证的安卓壳项目专属定制覆盖到 `tauri android init` 生成的 gen/android。
#
# 背景：gen/android 是每次 init 全新生成的派生产物、不入库。Tauri 模板默认 MainActivity
# 只做无参 enableEdgeToEdge()、主题用 DayNight 默认、defaultConfig 关闭明文；而 ui79 壳在
# 本机生成工程里另做了系统栏深色透明、返回键层级、手机竖屏/平板旋转、横屏隐藏状态栏、
# 深色窗口背景等定制，此前只留在本机磁盘，CI/干净环境 init 后会回退模板默认（表现为底部
# 白边、返回与旋转行为不一致）。本脚本在 init 之后、build 之前把仓库 src-tauri/android-overlay
# 里已核对的壳源文件铺进 gen/android，铺入启动器图标，并对齐 defaultConfig 明文开关；
# 幂等，可重复执行。
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$repo_root"

overlay="src-tauri/android-overlay"
gen_app="src-tauri/gen/android/app"

if [[ ! -d "$gen_app" ]]; then
  echo "error: $gen_app 不存在，请先执行 tauri android init" >&2
  exit 1
fi

if [[ ! -d "$overlay/app" ]]; then
  echo "error: 缺少覆盖层目录 $overlay/app" >&2
  exit 1
fi

# 1) 覆盖壳源文件：overlay/app 内相对路径与 gen/app 对齐；只覆盖列出的 MainActivity 与
#    主题，保留模板生成的 generated Kotlin、layout、colors、strings 等其余文件。
mkdir -p "$gen_app"
cp -a "$overlay/app/." "$gen_app/"
echo "已覆盖壳源文件：MainActivity.kt、values/themes.xml、values-night/themes.xml"

# 2) 铺入启动器图标：tauri android init 不会把 src-tauri/icons/android 复制进 res，
#    res 会留模板默认图标；这里把仓库图标铺到与 init 相同的 res 路径，并删掉模板默认
#    矢量前景/背景残留，避免自适应图标回退到占位矢量。
icons_src="src-tauri/icons/android"
icons_dst="$gen_app/src/main/res"
if [[ ! -d "$icons_src" ]]; then
  echo "error: 缺少图标目录 $icons_src" >&2
  exit 1
fi
mkdir -p "$icons_dst"
cp -a "$icons_src/." "$icons_dst/"
rm -f "$icons_dst/drawable-v24/ic_launcher_foreground.xml"
rm -f "$icons_dst/drawable/ic_launcher_background.xml"
echo "已铺入启动器图标并移除模板默认矢量残留"

# 3) 对齐 defaultConfig 明文开关为 true（debug 块模板已是 true；release 继承 defaultConfig）。
gradle="$gen_app/build.gradle.kts"
if [[ ! -f "$gradle" ]]; then
  echo "error: 缺少 $gradle" >&2
  exit 1
fi
if grep -qE '^([[:space:]]*)manifestPlaceholders\["usesCleartextTraffic"\] = "false"[[:space:]]*$' "$gradle"; then
  sed -i -E 's/^([[:space:]]*)manifestPlaceholders\["usesCleartextTraffic"\] = "false"[[:space:]]*$/\1manifestPlaceholders["usesCleartextTraffic"] = "true"/' "$gradle"
  echo "已将 defaultConfig usesCleartextTraffic 对齐为 true"
elif grep -qE 'manifestPlaceholders\["usesCleartextTraffic"\] = "true"' "$gradle"; then
  echo "usesCleartextTraffic 已是 true，无需修改"
else
  echo "error: $gradle 未找到 usesCleartextTraffic 占位符，需人工核对" >&2
  exit 1
fi
grep -n 'usesCleartextTraffic' "$gradle"