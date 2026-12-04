# Android 构建说明

本项目桌面端与安卓端共用同一套 Rust 后端，前端壳不同：

- 桌面壳：`vite.config.ts`，根目录 `ui/`，产物 `dist/`，由 `tauri.conf.json` 的 `beforeBuildCommand: npm run build` 驱动。
- 安卓壳：`vite.shell.config.ts`，根目录 `ui-frozen/`，产物 `dist-shell/`，由 `tauri.android.json` 覆盖前端产物目录并清空前端构建钩子（前端由 `npm run build:shell` 单独生成）。

出安卓 APK 时通过 `--config tauri.android.json` 合并这份覆盖配置；不要把安卓壳产物写进默认的 `dist/`。

## 环境前提（本地实测版本）

| 组件 | 版本 / 说明 |
| --- | --- |
| Node.js | 22.23.3（`engines` 范围 `>=22.18.0 <23`，见 `.nvmrc`） |
| Rust | stable（本地 1.100.1；CI 用 `dtolnay/rust-toolchain@stable`，仓库不钉 `rust-toolchain.toml`） |
| Android SDK | 本机 `ANDROID_HOME` 指向 SDK 目录 |
| NDK | 本机 `27.2.12479018`；CI 用 ubuntu-24.04 runner 预装的 `27.3.13750724`（同 r27 LTS 线），`NDK_HOME` 指向 NDK 目录 |
| JDK | 17（`JAVA_HOME` 指向 JDK 17） |
| Tauri CLI | `2.13.0`，由 devDependency `@tauri-apps/cli` 提供，`npm ci` 装入 `node_modules/.bin`，无需全局安装；Gradle Rust 构建任务经 `npm run tauri` 调用它 |
| 前端锁定 | Vue 3.5.43、Vite 8.3.2、TypeScript 6.0.3，见 `package.json` 与 `package-lock.json` |

## 本地出包步骤

在仓库根目录：

1. 安装前端依赖：`npm ci`。
2. 生成安卓壳前端：`npm run build:shell`（产物 `dist-shell/`）。
3. 首次生成安卓工程（`src-tauri/gen/android/` 已被 gitignore，由命令生成）：`tauri android init`。
4. 出 arm64 APK：

   ```
   tauri android build --apk --target aarch64 --config tauri.android.json
   ```

   `--config` 必须传这份安卓覆盖配置；命令行内联 JSON 会被 shell 转义弄坏，不要用。
5. 产物：`src-tauri/gen/android/app/build/outputs/apk/universal/release/` 下的 release APK；本机派生工程绑了 debug 签名，文件名是 `app-universal-release.apk`，CI fresh 工程未绑 release 签名，文件名是 `app-universal-release-unsigned.apk`。CI 上传用 `outputs/apk/**/*.apk` 通配，兼容两种命名。

## 签名说明

- 当前 release 构建在 `src-tauri/gen/android/app/build.gradle.kts` 中使用 `signingConfig = signingConfigs.getByName("debug")`，即走 Android debug 签名；仓库和备份都不含任何 keystore。
- 在别的机器或 CI 上构建，会使用该环境本机生成的 debug 密钥，签名身份与已安装的旧包不同：**不能覆盖安装、数据互不连通**，但界面、功能、行为等价。
- 正式发版需要自建 release keystore 并通过 CI secrets 注入签名；密钥不进仓库、不进备份。在那之前，CI 与自测包均为 debug / 未签名形态。

## 派生产物（不入库，由构建重新生成）

`dist/`、`dist-shell/`、`target/`、`src-tauri/gen/android/`、`src-tauri/gen/schemas/` 均为构建派生产物，已在 `.gitignore` 忽略；删除后不影响源码完整性，构建会重新生成。

## CI

安卓 arm64 APK 由 `.github/workflows/android.yml` 在 push、Pull Request 或手动触发时构建，产物作为 workflow artifact `bili-music-android-arm64` 上传；当前为 debug 签名，不读取签名 secrets。

## 上游插件兼容补丁

- `tauri-plugin-media-session 0.2.4`（Cargo.lock 锁定）的安卓工程仍写 `compileSdk = 34`，而 tauri-android 2.11.3 的 AAR metadata 要求依赖它的库 compileSdk ≥ 36，全新环境 AGP 的 `checkReleaseAarMetadata` 会失败。
- `scripts/android/patch-media-session-sdk.sh` 在 `tauri android init` 之后、`tauri android build` 之前，把锁定插件脚本的 compileSdk 精确对齐到 37（与本机已验证出包状态等价，脚本幂等）；CI 的对应步骤为「对齐 media-session 插件 compileSdk 到 37」。
- 该补丁只改 cargo registry 解包出的插件 Gradle 脚本，不改插件 Rust 或前端行为；若以后升级 media-session 版本，需同步核对脚本里的插件目录名与 compileSdk 目标。
