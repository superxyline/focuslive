# Focus Live（专注直播）交接文档

> 更新：2026-12-22。新对话请先通读本文。
> 旧的 `docs/HANDOVER_2026_09_*.md` 与 `CUSTOM_DEV_SUMMARY.md` 已删除（此前被 `.gitignore` 忽略、从未入库，删掉后不存在于任何提交中）。

## 0. 一句话现状

- 仓库：`E:/codex/pure_live`，分支 **`custom`**，远端 **`superxyline/focuslive`**（GitHub + Gitee 双推）
- 当前 HEAD：`4cc94afe7`（tag **`v2.8.4`**，已发 GitHub + Gitee）
- 版本：`pubspec.yaml` = **`2.8.4+6056`**；App 显示名 **专注直播 / Focus Live**，Android 包名 **`com.superxyline.purelive`**（不改），Dart 包名 `pure_live`（不改）
- 平台：B站 / 斗鱼 / 虎牙 / 抖音 / 快手；一套 APK 手机 / 平板 / 电视三套 UI
- 服务端 `nas/`：Node/Fastify + Vue3，**1.0.2** 已挂在 v2.8.2 Release（三端只随大功能更新）

## 1. 近期版本与未发版提交

| 版本 | 提交 / tag | 要点 |
| --- | --- | --- |
| v2.8.4 | `4cc94afe7` / `v2.8.4` | 弹幕样式/增强、自动换台、定时关闭增强、截图进系统相册、斗鱼/虎牙礼物真实图标、平台主题色、平台页签图标/筛选；修复按房间记忆音量、平台页签银白条、弹幕列表灰块 |
| v2.8.3 | `d0a90dabe` / `v2.8.3` | B站 play-gateway `try_look=1` 游客原画兜底；TV 弹幕零重叠（无空车道宁丢不叠、同文本 6 秒去重）；检查更新/关于地址切到 `focuslive` |
| v2.8.2 | `59bd8ed48` / `v2.8.2` | 关注「已开播」刷新合并为单通道并发池（三端）；房间「画面弹幕」开关改本地状态；B站平台限制分类提示；斗鱼续期加固；摘除空壳页大小选择器 |
| v2.8.1 | `63d5f89a2` / `v2.8.1` | 分页并发竞态根治（代次+同步占位）；斗鱼分页 40→120 |
| v2.8.0 | — | 改名专注直播；抖音游客 ttwid 注册接口 + 搜索 cursor 翻页；斗鱼过滤轮播/游客兜底；PiP 两段式 |

**v2.8.2 的 5 个 Release 资产**：3 个 APK + `focuslive-1.0.2.fpk` + `focus_live_portable_1.0.2.zip`（服务端 1.0.2）。**v2.8.3 / v2.8.4 只有 3 个 APK**（服务端无改动）。

## 2. 环境、构建与验证

- Flutter：`E:/codex/tools/flutter/bin/flutter.bat`（3.47.0，见 `.fvmrc`）；也可 `$env:PURE_LIVE_FLUTTER` + `tool/flutterw.ps1`
- 静态分析：`flutter.bat analyze lib/` → **零 error**，约 62 条存量 warning/info（不要试图全清）
- 单测：**本机 `flutter test` 跑不起来**（`dart_quickjs` 原生构建缺 MSVC `stdio.h`，与业务无关）；纯逻辑验证用 `dart.exe run` 写临时脚本
- 构建：`flutter.bat build apk --release --split-per-abi` → `build/app/outputs/flutter-apk/app-{arm64-v8a,armeabi-v7a,x86_64}-release.apk`
- versionCode 偏移：`--split-per-abi` 自动加 ABI 前缀（arm64 +2000 / v7a +1000 / x86_64 +4000），非 gradle 配置
- 不要用 `tool/publish_local_release.ps1`（上游流程，gh CLI + liuchuancong 仓库），也不要全仓 `dart format .`
- adb：`C:/Users/13017/AppData/Local/Android/Sdk/platform-tools/adb.exe`；设备 IP/端口会漂，用 `adb mdns services` 发现
  - 电视（小米 MiTV-MFTR0，Android 14，**32 位 armeabi-v7a**）：`192.168.31.237:5555`（息屏/重启后需重开「网络调试」，否则 5555 拒绝连接）
  - 手机/平板：arm64，端口每次重启变
- 网络：本机默认代理 `http://127.0.0.1:7350`；NAS 代理 `http://192.168.31.26:7890`
  - 推 Gitee：remote `gitee`；推 GitHub：remote **`github-ssh`**（`github` 走 ghproxy，对新仓库名返回 500，别用）

## 3. 发版流程（Android App）

1. `pubspec.yaml` 版本号 +1（如 `2.8.4+6056`）；`RELEASE_NOTES.md` 顶部加章节；`README.md` 加【v2.8.x】条目
2. `flutter analyze lib/` → 构建三架构 APK
3. `git commit`（Conventional Commit）→ `git tag -a vX.Y.Z` → `git push gitee custom vX.Y.Z`、`git push github-ssh custom vX.Y.Z`
4. 发版脚本：复制 `E:/codex/_release_283/` → `E:/codex/_release_284/`，改 `make_body.py` / `release_*.py` 里的 `TAG`、`VERSION` 与资产名（仓库已是 `focuslive`）
   - `make_body.py`：从 `RELEASE_NOTES.md` 抽本节 + 现算 APK SHA-256 → `release_body.md`
   - `release_283.py`：GitHub 建 Release 并上传资产；`release_gitee_283.py`：Gitee 建发行版（**附件配额满，只写正文，下载走 GitHub 直链**）
   - 凭证从 `git credential fill` 读（不要写进文档/仓库）
5. 核对：GitHub `releases/latest`、Gitee `focuslive/releases/latest`；Gitee 旧路径 `.../purelive/releases/latest` 仍会返回新版本（老客户端检查更新靠它）
6. 资产命名：`FocusLive-X.Y.Z-{abi}.apk`；Release 标题「专注直播 vX.Y.Z · Focus Live」
7. 注意：`release_body.md` 里的 SHA 必须与**已上传的 APK** 一致；生成正文后别再重新构建

## 4. 服务端（NAS / 云 / Windows 绿色包）

- 源码：`nas/server/src`（TS，Fastify）、`nas/webui/src`（Vue3）；数据加密/同步/弹幕代理都在服务端
- 发布节奏：**三端不跟每个 App 小版本**，只在大功能或平台取流协议变更时统一发版（README 已写明）
- 部署：
  - 飞牛：应用中心手动安装 `focuslive.fpk`（覆盖升级，`appname=purelive` 未变，数据保留）
  - Docker / 云：`git pull && cd nas/deploy && docker compose up -d --build`（服务名/容器名仍是 `purelive`，镜像名 `focuslive-nas`；本机无 docker 未验镜像）
  - Windows 绿色包：`E:/codex/focuslive-portable/focus_live_portable/`（解压双击 `启动.bat`）
- 构建产物：
  - `bash nas/fnos/build_fpk.sh` → `nas/fnos/focuslive.fpk`（产物不入库，`.gitignore` 已处理）
  - `bash nas/portable_build.sh` → `E:/codex/focuslive-portable/`
  - WebUI：`cd nas/webui && npm run build`；服务端：`cd nas/server && npm run build`
- 本地冒烟：`PORT=18090 PURE_LIVE_DATA_DIR=<dir> PURE_LIVE_WEBUI_DIR=<dir> node nas/server/dist/index.js`，curl `/api/health`、`/api/sites/bilibili/rooms/189382/play-urls?quality=原画`
- 坑：Fastify `setErrorHandler` 必须在 `app.register(...)` **之前**；`build_fpk.sh` 不能用 `rm -rf app/server`（触发安全拦截），已改覆盖式同步；repack 用仓库内临时目录（Windows `mktemp -d` 带盘符 tar 不认）
- 服务端 1.0.2 已同步：B站三级兜底（WBI→免签→不限档）+ 限制分类 + play-gateway + `accept_qn` 并集；斗鱼游客兜底 + ws `expire=0`；抖音 ttwid 注册接口；虎牙 gid 四态 + 4K/HDR 剔除；WebUI 取流错误直出

## 5. 改名（2026-12-13）现状

- 已改：仓库 `superxyline/focuslive`、fpk 显示名 `Focus Live 直播`、Docker 镜像 `focuslive-nas`、服务端包名 `focus-live-nas-server`、WebUI 标题「专注直播 Web · Focus Live」、CI 产物名 `FocusLive-*`、检查更新地址 `gitee.com/superxyline/focuslive`、fpk/zip 产物名 `focuslive-*` / `focus_live_portable_*`
- **故意保留**：Dart 包名 `pure_live`、`com.superxyline.purelive`、fpk `appname=purelive`、同步协议 `app:'pure_live'`、`PURE_LIVE_*` 环境变量、Docker 服务/容器名 `purelive`、本地目录 `E:/codex/pure_live`
- 改名改了就是新应用或会破坏老用户升级，不要动

## 6. 关键代码索引

| 模块 | 位置 |
| --- | --- |
| B站取流/限制分类/play-gateway | `lib/core/site/bilibili_site.dart`（测试 `test/bilibili_play_gateway_test.dart`） |
| 斗鱼取流/续期/FLV 中继 | `lib/core/site/douyu_site.dart`、`lib/core/site/douyu/douyu_utils.dart`、`douyu_flv_relay.dart` |
| 虎牙 / 快手 / 抖音取流 | `lib/core/site/{huya,kuaishou,douyin}_site.dart` |
| 抖音搜索（a_bogus 移植） | `lib/core/site/douyin/douyin_search.dart`、`douyin_search_sign.dart`（与 simple_live fork 同源，APACHE-2.0） |
| 关注刷新并发池 | `lib/modules/favorite/favorite_controller.dart`、`lib/tv/pages/tv_home_page.dart` |
| 播放器控制 / 弹幕开关 | `lib/modules/live_play/widgets/video_player/video_controller.dart` |
| 播放内核 | `lib/player/adapters/media_kit_adapter.dart` |
| TV 播放页弹幕（零重叠/去重） | `lib/tv/pages/tv_play_page.dart`（`_pickLane` / `_onMessages`） |
| TV 设置页 / 主页 | `lib/tv/pages/tv_settings_page.dart`、`tv_home_page.dart` |
| 更新检查与弹窗 | `lib/common/utils/update_checker.dart`、`lib/common/widgets/update_available_dialog.dart` |
| 服务端取流 | `nas/server/src/sites/{bilibili,douyu,huya,douyin,kuaishou}.ts`、`nas/server/src/index.ts` |
| 服务端 WebUI 播放页 | `nas/webui/src/pages/Room.vue` |

## 7. 已知限制 / 待验证 / 待办

- **未实机回归**（v2.8.2/v2.8.3 都没装机验证过）：关注列表下播是否及时消失、整体刷新速度、直播间关弹幕后再开、B站游客原画能否播/能播多久、TV 弹幕零重叠视觉、更新弹窗「忽略此版本」能否点击（需发版后在真机验）
- **B站「迷影社」545007**：实测 `all_special_types` 含 1、`is_sp=1`、`playurl=null`，是**大会员专属**，App 只负责提示；登录大会员能否播未验证（本地无大会员 cookie）
- **抖音搜索**：实测游客只给 ttwid 仍返回 `status_code=2483 请先登录`，需网页登录完整 Cookie；原生搜索仍可能被风控（`verify_check`），App 会提示并用「用网页搜索抖音」兜底；**主播搜索未做**（`searchAnchors` 仍 throw）；「搜索授权」Cookie 用途拆分未做（已评估 `sunset-L/dart_simple_live_fork`，决定暂不做）
- **服务端差距**：抖音 720p 网页兜底（播放器侧，不适用）、斗鱼登录态自动续期（LTP0）未实现、虎牙用 `sFlvAntiCode` 而非 TUP；Docker 镜像未本地验证
- **不做**：主播开播提醒（用户明确不做；通知基建有三缺口：Android 13+ 权限、`cancelAll` 误伤、点击回调）
- **安全**：旧交接文档（已删、从未入库）里出现过明文 Gitee token，若该 token 仍有效建议用户吊销重置；仓库里别再写任何 token
- **Rust 评估结论**（2026-12-20）：不建议全量重写；若用 Rust 只能走「Flutter 界面 + `flutter_rust_bridge` 调 Rust 纯函数内核（签名/协议解析/限制分类）」，运行效率几乎无提升，只有 NAS 服务端也 Rust 化共用核心才划算；**目前未动任何代码**，可先做真机 profiling 再决定
- **上游 / fork 巡检（12-19）**：上游 `liuchuancong/pure_live` 12 月只有两条 macOS 修复；`wzgrx/PureLive` 新分支 `feat/live-translate` 是实时字幕/翻译设计（架构不同，不能直搬，可做将来参考）；研究克隆在 `E:/codex/_research/`
- 上游 `simple_live` / `wzgrx` 的 B站 play-gateway 思路已吸收；`gid` 四态、4K HDR、斗鱼 ws `expire=0` 已在服务端实现

## 8. 下一对话建议

1. v2.8.4 已发布（`4cc94afe7` / tag `v2.8.4`，Release 含三架构 APK，正文/README/RELEASE_NOTES 已更新，`_release_284/` 保留脚本）
2. 装机回归：平板已装 v2.8.4 arm64 验证过平台页签/弹幕列表/截图相册；手机/电视需装新包回归（电视需先重开网络调试）
3. 可选需求池：抖音主播搜索、搜索授权隔离、B站大会员登录后验证、绿色包/FPK 服务端后续更新

## 9. 协作约定

- 中文回复；提交前跑 `flutter analyze lib/`；提交保持单一主题
- **用户要求：除非明确要求，不要主动用 adb 模拟点击/截图做自动测试**；装机命令可以按需执行
- 用户偏好直接动手出结果，先查证再下结论；涉及删除/改名/发版先确认范围
