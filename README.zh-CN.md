# StreamProbe

[English](README.md) | [简体中文](README.zh-CN.md)

[![Flutter CI](https://github.com/kpld/flutter-stream-probe/workflows/Flutter%20CI/badge.svg)](https://github.com/kpld/flutter-stream-probe/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

**StreamProbe 是一款面向开发者和集成商的 Flutter 流媒体播放器与诊断探针：界面采用 Flutter 构建，播放引擎基于手写 Android 原生 Media3（ExoPlayer）层并通过 Platform Channel 桥接——不依赖任何现成 Flutter 播放器插件。**

输入或导入 **RTSP / HLS / DASH / MP4** 流地址即可立即播放，同时在半透明诊断浮层中以 1 Hz 实时展示播放状态、首帧启动耗时、音视频编码、码率、帧率、丢帧数、卡顿缓冲统计、估算带宽与分类错误信息，完整适配 **Android 手机** 与 **Android TV / 机顶盒遥控器**。

---

## 实机截图（Android TV — HK1 BOX S905X3，Android 9）

| 首页（TV 网格布局 + 遥控器焦点框） | 播放页 + 实时诊断浮层（1 Hz） |
|---|---|
| ![TV Home](docs/screenshots/tv_home.png) | ![TV Player Diagnostics](docs/screenshots/tv_player_diagnostics.png) |

| 暂停常驻控制条（左侧竖向音量条 + 底部居中播放/暂停） | 遥控器播放菜单 |
|---|---|
| ![TV Player Paused](docs/screenshots/tv_player_paused.png) | ![TV Player Menu](docs/screenshots/tv_player_menu.png) |

| 局域网 RTSP 实机播放（MediaMTX + FFmpeg → HK1 BOX） | 添加流地址 | 导入 M3U | 设置 |
|---|---|---|---|
| ![TV Player RTSP](docs/screenshots/tv_player_rtsp.png) | ![Add Stream](docs/screenshots/tv_add_stream.png) | ![Import M3U](docs/screenshots/tv_import_m3u.png) | ![Settings](docs/screenshots/tv_settings.png) |

---

## 定位与边界

- **v1 支持平台**：Android（手机、平板、Android TV / 机顶盒，`minSdk >= 21`）。
- **v1 不做的内容**：iOS（列为 v2 方向，待在 macOS 上实机验证后再发布）、DRM 绕过/破解（DRM 流仅走系统正常授权路径）、账号云同步、EPG 节目单抓取、录制/回看、投屏。
- **隐私与脱敏**：仓库内不包含任何真实客户地址或私密凭据；示例源均为公开测试流与可编辑的局域网 RTSP 模板。URL 中含 `user:pass@host` 凭据时，在频道列表、日志、错误提示与诊断复制文本中均自动脱敏。

---

## 核心功能

### 1. 频道与播放列表管理
- **内置公开测试源**：自适应 HLS（Mux、Apple BipBop 多音轨/字幕）、MPEG-DASH（DASH-IF）、MP4（国内直连 `xgplayer` 示例 + 境外 `Big Buck Bunny`）、Wowza 公开 RTSP（境外），以及可编辑的局域网 RTSP 模板。
- **添加 / 编辑流地址**：自动识别协议类型（`auto` / `hls` / `dash` / `rtsp` / `mp4`，支持手动修改），支持分组与保存前**测试播放**。
- **M3U / M3U8 导入**：支持 HTTP(S) 链接拉取、本地文件选择（Android 原生 SAF）与直接粘贴文本；支持预览勾选，坏行与孤立 `#EXTINF` 单独列出报错，不中断整体导入。
- **本地管理与持久化**：搜索过滤、收藏置顶、最近播放、长按/菜单操作（收藏、编辑、复制脱敏地址、删除），基于 `shared_preferences` 本地持久化。

### 2. Android 原生 Media3 播放层（Kotlin，无第三方播放器插件）
- 基于 **AndroidX Media3 1.5.1**（`media3-exoplayer` / `hls` / `dash` / `rtsp` / `ui` / `common`）手写 `PlayerController`。
- 播放/暂停/停止、点播进度条、直播 `LIVE` 标记与实时延迟（取不到不编造）、音量/静音、画面比例（适应/填充/拉伸）、全屏切换不重建播放器、点播播完自动退出播放页。
- 音轨与字幕轨信息实时透传到 Flutter 层供选择。
- RTSP 采用 **UDP 优先 + 超时自动回退 RTP over TCP**（`setForceUseRtpTcp(false)`，`setTimeoutMs(4_000L)`），同时兼容仅支持 UDP 的服务端（如 VLC 内置 RTSP 串流服务在 TCP 下会返回 `461 Unsupported transport`）以及海康/大华摄像头和公网 NAT 环境。
- **断流自动重连**：支持配置重连次数与指数退避间隔（默认 `2s / 5s / 10s`），UI 实时显示重连倒计时并可手动取消；重连不重置当前会话诊断统计。
- **可读错误分类**：将 `PlaybackException` 映射为「网络不可达 / 资源不存在 (404) / 格式不支持 / 解码失败 / 连接超时 / 未知错误」，并保留可一键复制的原始错误码。

### 3. 实时诊断面板（原生层 1 Hz 节流）
- 播放页可随时开关的半透明诊断浮层，包含：
  - 协议与脱敏地址、播放状态（缓冲中 / 播放中 / 已暂停 / 已结束 / 错误，含 LIVE 与直播延迟）
  - 首帧启动耗时（`ms`，从发出 `load` 指令到 `onRenderedFirstFrame`）
  - 视频：分辨率、视频帧率、渲染帧率、编码格式、码率、丢帧数
  - 音频：编码格式、采样率、声道数
  - 缓冲与网络：当前缓冲时长、卡顿缓冲次数与累计时长、Media3 `BandwidthMeter` 估算带宽（明确标注「估算」）
  - 最近一次错误（分类 + 原始码 + 时间）
- 取不到的指标统一显示 `—`，**绝不编造假数据**。
- 支持一键复制脱敏后的纯文本诊断报告，方便直接粘贴到 Issue 或工单。

### 4. Android TV 机顶盒与手机双端适配
- **响应式布局**：手机竖屏（`< 720dp`）单列列表，Android TV / 宽屏（`>= 720dp`）3–4 列网格；内置 `LEANBACK_LAUNCHER` 桌面入口与 TV Banner。
- **纯遥控器焦点导航**：卡片、顶栏图标、输入框、弹窗与播放器按钮均配高对比度青色焦点框；搜索框与表单输入框支持方向键上下移出，彻底杜绝 TV 输入框焦点死锁。
- **播放页遥控器快捷键**：
  - `OK / 确认键`：暂停 / 继续（暂停时顶栏、左侧音量条、进度条与底栏按钮常驻不消失；继续播放后 3 秒自动隐藏）
  - `左 / 右方向键`（连按或长按）：点播连续快退 / 快进 10 秒（带 800ms 防旧进度回弹保护）；直播流切换上/下一个频道
  - `上方向键`：焦点移至左侧竖向音量条（上下键连续 ±5% 调音量、OK 静音、右键切回进度条/按钮）
  - `下方向键`：焦点落到底部按钮行（`播放/暂停 ↔ 画面比例 ↔ 音轨/字幕 ↔ 诊断面板 ↔ 全屏` 精准逐格切换）
  - `菜单键 / Info`：弹出 TV 播放菜单（首项为开关诊断面板，同时支持音轨、比例、静音、全屏）
  - `返回键`：诊断面板开着时先只关闭诊断面板；诊断面板关闭后再按返回键退出播放页回到首页
- **中英文双语界面**：默认自动跟随系统语言，设置页支持「自动 / EN / 中文」随时切换。

---

## 架构概览

```text
Flutter (Dart)
  UI / 频道与设置 Store (ChangeNotifier) / 诊断面板渲染
        │  MethodChannel ("streamprobe/player")
        │  EventChannel  ("streamprobe/player_events")
        │  PlatformView  ("streamprobe/player_view")
Android 原生层 (Kotlin)
  PlayerController：ExoPlayer 生命周期、轨道管理、自动重连、1 Hz 统计采集
  PlayerPlatformView：Media3 PlayerView (surface_type="texture_view")
        │
  AndroidX Media3 1.5.1 (ExoPlayer + HLS / DASH / RTSP)
```

完整的跨端通信协议见 [docs/CHANNEL_CONTRACT.md](docs/CHANNEL_CONTRACT.md)。

---

## 设计取舍（Design Notes）

### 1. 原生层作为播放状态唯一事实源
Flutter 层不自行推测播放状态，只渲染原生层 `EventChannel` 回传的事件；`MethodChannel` 仅发送控制请求。这能彻底避免 RTSP 断流重连、后台恢复等边界场景下两端状态打架。

### 2. PlatformView 选择 `TextureView` 而非 `SurfaceView`
`streamprobe_player_view.xml` 为 `PlayerView` 指定了 `app:surface_type="texture_view"`。虽然 `SurfaceView` 在部分设备上可少一次合成拷贝，但其独立打洞图层常导致半透明 Flutter 浮层（诊断面板、控制条、错误卡片）层级错乱，且 `adb screencap` 截屏容易黑屏。对于以实时诊断为核心的播放器，`TextureView` 带来的确定性合成效果是最合理的技术取舍。

### 3. 使用内置 `ChangeNotifier` 而非 BLoC / Riverpod
本项目的状态图清晰紧凑（`ChannelStore`、`SettingsStore`、`PlayerViewModel`），直接使用 Flutter 内置 `ChangeNotifier` + `ListenableBuilder` 依赖最轻、可读性最高，避免为框架而框架。

### 4. ABI 策略与 32 位机顶盒固件
正式版通过 `--split-per-abi` 输出 `armeabi-v7a`、`arm64-v8a` 与 `x86_64`。即便机顶盒芯片本身是 64 位（如 HK1 BOX 的 Amlogic S905X3），市面上大量 Android 9 机顶盒固件用户空间仍为 **32 位（`armeabi-v7a`）**，因此必须提供 `armeabi-v7a` 包。Flutter 不支持 32 位 x86 Android，本项目也不针对该 ABI。

### 5. 启动优化、生命周期与防泄漏
- **冷启动提速 6 倍**：`main.dart` 启动即渲染首帧（配深色启动背景 `#0B111A` 无白闪），后台异步加载 `SharedPreferences`。在 HK1 BOX S905X3（Android 9、`armeabi-v7a`）上实测，Release AOT 正式包（16.6 MB）冷启动仅需 **1.58 秒**（对比 Debug JIT 159 MB 包的 10.16 秒）。
- **旋转/全屏不重拉流**：`MainActivity` 声明 `android:configChanges`，`ExoPlayer` 实例由 `PlayerController` 持有，视图重挂载不中断播放。
- **前后台切换与释放**：切后台暂停并释放解码器（点播记录位置），回前台自动恢复点播位置或重连直播点；退出播放页释放 `ExoPlayer` 与所有 `Handler` 定时器，可通过 `adb shell dumpsys meminfo com.streamprobe.streamprobe` 复查内存稳定性。

---

## 构建与测试

```bash
# 获取依赖
flutter pub get

# 静态代码检查（与 CI 一致）
flutter analyze --fatal-infos

# 单元测试与 Widget 测试（共 13 项，覆盖 M3U 解析、URL 脱敏、协议识别、错误映射、TV 焦点与诊断面板）
flutter test

# 构建 Debug APK（含 armeabi-v7a / arm64-v8a / x86_64）
flutter build apk --debug

# 构建分 ABI Release 正式包（推荐真机安装）
# - app-armeabi-v7a-release.apk (16.6 MB)：32 位机顶盒（如 HK1 BOX S905X3）及老款手机
# - app-arm64-v8a-release.apk   (18.7 MB)：主流 64 位 Android 手机
# - app-x86_64-release.apk      (20.0 MB)：x86_64 模拟器
flutter build apk --release --split-per-abi
```

---

## 真机验证记录

- **已验证设备**：
  - **机顶盒**：HK1 BOX（Amlogic S905X3，Android 9，32 位 `armeabi-v7a`）—— `app-armeabi-v7a-release.apk`（16.6 MB），`adb shell am start -W` 实测冷启动 **1,583 ms**。
  - **手机**：OPPO / 一加 `PJA110`（`arm64-v8a`）。

### 验收清单

- [x] 机顶盒（HK1 BOX S905X3，Android 9，`armeabi-v7a`）：全界面遥控器导航、搜索框方向键脱困、暂停常驻控制条、连续快退/快进、左侧竖向音量条、播放菜单、分层返回键、点播播完自动退出
- [x] 手机（`PJA110`）：HLS / DASH / MP4 播放、横竖屏布局适配、自动/中/英语言切换
- [x] 诊断面板：`TextureView` 上 1 Hz 实时刷新（`adb screencap` 实测画面与浮层完整合成）、缺失项显示 `—`、脱敏复制
- [x] RTSP：局域网 RTSP 直播流已在 HK1 BOX 实机播放验收（MediaMTX + FFmpeg H.264/AAC 与 VLC 3.0 UDP 优先传输；正式签名无缝覆盖升级已验证）
- [ ] 错误地址 / 404 / 不支持格式分类与原始码复制真机验收
- [ ] 前后台切换、屏幕旋转与反复进出播放页内存稳定性复查（`dumpsys meminfo`）
- [ ] 含坏行的 M3U 真机导入验收（解析逻辑已通过 `test/m3u_parser_test.dart` 单元测试）

---

## 相关项目

- [BoxAdbTool](https://github.com/kpld/BoxAdbTool) — Android TV / 机顶盒 ADB 调试工具
- [kdsp-media3-demo](https://github.com/kpld/kdsp-media3-demo) — Android 原生 Media3 播放示例
- [private-protocol-player-demo](https://github.com/kpld/private-protocol-player-demo) — 私有流媒体协议播放器示例

---

## v2 规划（v1 未实现）

- iOS 原生 `AVPlayer` 播放层（复用同一套 Platform Channel 契约）
- 可选 `ijkplayer` 第二引擎切换
- 结构化 JSON 诊断日志导出为文件
- 画中画（PiP）

---

## 开源许可（License）

本项目基于 [MIT License](LICENSE) 开源。
