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
3. 生成安卓工程（`src-tauri/gen/android/` 已被 gitignore，由命令生成）：`tauri android init --ci --skip-targets-install`。
4. 应用安卓壳覆盖层：`bash scripts/android/apply-android-overlay.sh`（见下节；幂等，可重复执行）。
5. 出 arm64 APK：

   ```
   tauri android build --apk --target aarch64 --config tauri.android.json
   ```

   `--config` 必须传这份安卓覆盖配置；命令行内联 JSON 会被 shell 转义弄坏，不要用。
6. 产物在 `src-tauri/gen/android/app/build/outputs/apk/` 下。CI 用 `--debug` 出 debug 调试包，位于 `debug/`（`app-debug.apk`），由 Android 自动 debug 签名、可安装；上传用 `outputs/apk/**/*.apk` 通配，兼容不同 buildType 与命名。

## 安卓壳覆盖层（src-tauri/android-overlay）

`gen/android` 是每次 `tauri android init` 全新生成的派生产物、不入库，而 Tauri 模板默认的 MainActivity、主题与启动器图标并不包含本项目的定制。项目专属、需要在每次生成后重新铺入的内容保存在入库的 `src-tauri/android-overlay/` 与 `src-tauri/icons/android/`，由 `scripts/android/apply-android-overlay.sh` 在 init 之后、build 之前复制到 `gen/android/app` 对应路径，铺入启动器图标，并对齐 `defaultConfig` 的明文开关：

- `app/src/main/java/com/bili/music/MainActivity.kt`：系统栏 `enableEdgeToEdge` 深色透明、系统返回先交给页面 `window.__androidBack()` 逐层返回、未处理再退后台；手机（最小宽度 < 600dp）锁竖屏、平板自由旋转；横屏隐藏状态栏。
- `app/src/main/res/values/themes.xml` 与 `values-night/themes.xml`：固定 Dark 主题、窗口底色 `#FF0A0A0B`、状态栏/导航栏透明、关闭系统强制对比遮罩，避免底部透出浅色白边。
- `app/build.gradle.kts` 的 `usesCleartextTraffic` 默认值对齐为 `true`（debug 块模板已是 `true`，release 继承 defaultConfig）。
- 启动器图标：`tauri android init` 不会把 `src-tauri/icons/android` 复制进 res，APK 会留模板默认图标；脚本把仓库自适应图标（`mipmap-anydpi-v26/ic_launcher.xml`、各 dpi 位图与前景、`values/ic_launcher_background.xml`）铺到 `gen/android/app/src/main/res/`，并删除模板默认的 `drawable-v24/ic_launcher_foreground.xml`、`drawable/ic_launcher_background.xml` 矢量残留，避免自适应图标回退到占位矢量。

Manifest 由模板生成，默认已带 INTERNET 等所需权限，与 ui79 包一致，覆盖层不另改权限。

未固化进覆盖层的是 release 签名配置：历史本机 release 包曾临时绑定 debug 签名；正式发版应自建 release keystore 并通过 CI secrets 注入，密钥不进仓库、不进备份。

## 签名说明

- CI 走 debug buildType，由 Android 用 runner 本机生成的 debug 证书自动签名；debug 证书身份与已安装的旧包不同：**不能覆盖安装、数据互不连通**，但界面、功能、行为等价。
- debug 调试包 Rust 未优化、体积偏大，只用于干净环境复现构建与自测对照；正式发版需要 release 构建并自建 release keystore，通过 CI secrets 注入签名，密钥不进仓库、不进备份。

## 派生产物（不入库，由构建重新生成）

`dist/`、`dist-shell/`、`target/`、`src-tauri/gen/android/`、`src-tauri/gen/schemas/` 均为构建派生产物，已在 `.gitignore` 忽略；删除后不影响源码完整性，构建会重新生成。`src-tauri/android-overlay/` 与 `scripts/android/` 是入库的壳源覆盖与脚本，不属于派生产物。

## CI

安卓 arm64 调试包由 `.github/workflows/android.yml` 在 push、Pull Request 或手动触发时用 `--debug` 构建，debug 签名、可安装，不读取签名 secrets；产物作为 workflow artifact `bili-music-android-arm64` 上传。CI 步骤顺序为：init → 应用壳覆盖层 → 对齐 media-session compileSdk → 构建 → 上传。

## 上游插件兼容补丁

- `tauri-plugin-media-session 0.2.4`（Cargo.lock 锁定）的安卓工程仍写 `compileSdk = 34`，而 tauri-android 2.11.3 的 AAR metadata 要求依赖它的库 compileSdk ≥ 36，全新环境 AGP 的 `checkReleaseAarMetadata` 会失败。
- `scripts/android/patch-media-session-sdk.sh` 在 `tauri android init` 之后、`tauri android build` 之前，把锁定插件脚本的 compileSdk 精确对齐到 37（与本机已验证出包状态等价，脚本幂等）；CI 的对应步骤为「对齐 media-session 插件 compileSdk 到 37」。
- 该补丁只改 cargo registry 解包出的插件 Gradle 脚本，不改插件 Rust 或前端行为；若以后升级 media-session 版本，需同步核对脚本里的插件目录名与 compileSdk 目标。