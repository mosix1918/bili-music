#!/usr/bin/env bash
# 对齐 tauri-plugin-media-session 0.2.4 安卓库的 compileSdk 到 37。
#
# 背景：上游 0.2.4 的 android/build.gradle.kts 仍写 compileSdk = 34，而 tauri-android
# 2.11.3 的 AAR metadata 要求依赖它的库 compileSdk >= 36，AGP 的 checkReleaseAarMetadata
# 因此在全新环境失败（CI 报错：':tauri-plugin-media-session is currently compiled against
# android-34'）。本机此前手工改过 cargo registry 缓存才出包，该改动未入库、换环境复现
# 不了。本脚本在 CI 全新环境按 Cargo.lock 锁定的 0.2.4 精确对齐到与本机出包等价的 37；
# 插件版本升级后需同步核对本脚本。
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$repo_root"

# 解包当前 workspace 依赖到 registry src，保证插件目录存在。
cargo fetch

registry_src="${CARGO_HOME:-$HOME/.cargo}/registry/src"
plugin_dir="$(find "$registry_src" -maxdepth 2 -type d -name 'tauri-plugin-media-session-0.2.4' | head -n 1)"
if [[ -z "$plugin_dir" ]]; then
  echo "error: 未在 $registry_src 找到 tauri-plugin-media-session-0.2.4" >&2
  exit 1
fi

gradle="$plugin_dir/android/build.gradle.kts"
if [[ ! -f "$gradle" ]]; then
  echo "error: 缺少插件 Gradle 脚本 $gradle" >&2
  exit 1
fi

if grep -qE '^[[:space:]]*compileSdk = 34[[:space:]]*$' "$gradle"; then
  sed -i -E 's/^([[:space:]]*)compileSdk = 34[[:space:]]*$/\1compileSdk = 37/' "$gradle"
  echo "已将 media-session 插件 compileSdk 34 对齐为 37"
elif grep -qE '^[[:space:]]*compileSdk = 37[[:space:]]*$' "$gradle"; then
  echo "media-session 插件 compileSdk 已是 37，无需修改"
else
  echo "error: $gradle 的 compileSdk 既非 34 也非 37，需人工核对" >&2
  grep -n 'compileSdk' "$gradle" >&2 || true
  exit 1
fi

grep -n 'compileSdk' "$gradle"
