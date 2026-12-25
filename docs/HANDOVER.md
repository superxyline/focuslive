# Focus Live（专注直播）交接文档

> 更新：2026-12-25。新对话请先通读本文。
> 旧文档（`docs/` 下的 `README.md`、`BUILD_AND_RELEASE.md`、`PLATFORM_COMPATIBILITY.md`、`PERFORMANCE.md`、`TV_MODE_PLAN.md`、`WEBDAV.md` 等上游/历史文档）已于本次清理删除；本文是唯一交接文档，已吸收仍有效的关键信息。

## 0. 一句话现状

- 仓库：`E:/codex/pure_live`，分支 **`custom`**，远端 **`superxyline/focuslive`**（Gitee remote `gitee`、GitHub remote **`github-ssh`**）
- 当前 HEAD：`8a51bf39f`（`v2.8.4` 之后的文档提交）；最新 tag **`v2.8.4`**（`4cc94afe7`，已发 GitHub + Gitee）
- 版本：`pubspec.yaml` = **`2.8.4+6056`**；下一版应为 **`2.8.5+6057`**
- App 显示名 **专注直播 / Focus Live**；Android 包名 **`com.superxyline.purelive`**（不改）；Dart 包名 `pure_live`（不改）
- 平台：B站 / 斗鱼 / 虎牙 / 抖音 / 快手；一套 APK 三套 UI（手机 / 平板 / 电视）
- 服务端 `nas/`：Node/Fastify + Vue3，**1.0.2** 已挂在 v2.8.2 Release（三端只随大功能更新）
- **工作区有 14 个未提交文件 = 4 项已实现、已装手机验证、但尚未发正式版的功能**（见第 2 节），下一版 v2.8.5 带走

## 1. 版本历史

| 版本 | 提交 / tag | 要点 |
| --- | --- | --- |
| **v2.8.4** | `4cc94afe7` / `v2.8.4` | 弹幕样式扩展/增强/TV 表情、自动换台、定时关闭增强（全屏顶栏入口+角标点击关闭）、截图进系统相册 `Pictures/FocusLive`（MediaStore 原生通道）、斗鱼/虎牙礼物真实图标、斗鱼 `gfid=0` 背包道具 emoji 兜底、礼物/SC 平台主题色、平台页签图标/隐藏空站点/搜索只看已关注、按房间记忆音量修复、更新弹窗忽略修复、平台页签银白条与弹幕列表灰块修复 |
| v2.8.3 | `d0a90dabe` / `v2.8.3` | B站 play-gateway `try_look=1` 游客原画兜底；TV 弹幕零重叠（无空车道宁丢不叠、同文本 6 秒去重）；检查更新/关于地址切 `focuslive` |
| v2.8.2 | `59bd8ed48` / `v2.8.2` | 关注「已开播」刷新合并为单通道并发池（三端）；房间「画面弹幕」开关改本地状态；B站平台限制分类提示；斗鱼续期加固；摘除空壳页大小选择器 |
| v2.8.1 | `63d5f89a2` / `v2.8.1` | 分页并发竞态根治（代次+同步占位）；斗鱼分页 40→120 |
| v2.8.0 | — | 改名专注直播；抖音游客 ttwid 注册接口 + 搜索 cursor 翻页；斗鱼过滤轮播/游客兜底；PiP 两段式 |

- **v2.8.2 的 5 个 Release 资产**：3 个 APK + `focuslive-1.0.2.fpk` + `focus_live_portable_1.0.2.zip`（服务端 1.0.2）。
- **v2.8.3 / v2.8.4 只有 3 个 APK**（服务端无改动）。
- v2.8.4 更新日志完整版在根目录 `RELEASE_NOTES.md` 顶部；README 也有【v2.8.4】条目与「更新记录」章节。

## 2. 未发版功能（工作区未提交，14 个文件，计划进 v2.8.5）

`git status --short` 当前 14 个 M 文件，对应下面 4 项功能（无新增文件；`lib/core/interface/live_site.dart` 也会显示 M，但只有 CRLF 行尾标记、`git diff` 为空，无实质改动）：

```
assets/translations/{en,zh}.json        lib/core/danmaku/{douyu,huya}_danmaku.dart
lib/common/models/{live_message,live_room}.dart   lib/core/site/bilibili_site.dart
lib/common/widgets/room_card.dart       lib/modules/favorite/favorite_page.dart
lib/modules/home/widgets/liquid_glass_bar.dart    lib/modules/live_play/controllers/live_play_controller.dart
lib/modules/live_play/widgets/{live_play_page,live_room_info_page}.dart   lib/tv/pages/tv_play_page.dart
```

### 2.1 五平台贵宾 / 舰长 / 在线观众数（手机实测通过）

| 平台 | 指标 | 实现 |
| --- | --- | --- |
| 斗鱼 | 贵宾 | `douyu_danmaku.dart` 解析 WS `oni` 包（`rid` 校验 + `vn` 非负整数）→ `LiveVipCount` → `LivePlayController.updateRuntimeAudience` 写入 `LiveRoom.vipCount` |
| 虎牙 | 贵宾 | `huya_danmaku.dart` 进房发 WUP `liveui/getVipBarListStat`（`VipListStatReq{tUserId@0, lPid@1}`，lPid=主播 uid；响应 `tRsp` 带 struct begin，字段 `lPid@0/iTotal@1/iTotalNum@2`）；监听推送 `6211`（无 struct begin）与 `6210`（`VipBarListRsp`：`iTotal@3/lPid@7/iTotalNum@10`）；`_readWupFuncName` 按函数名分发 WUP 响应（与礼物目录 `getPropsList` 分流） |
| B站 | 舰长 | `bilibili_site.dart` 新增 `getVipCount(LiveRoom)`：`xlive/app-room/v2/guardTab/topList?roomid&page=1&ruid&page_size=1` → `data.info.num`；`getInfoByRoom` 缺 `uid` 时用 `room/v1/Room/get_info` 兜底；`getRoomDetail` 补 `userId = room_info.uid`；控制器进房后异步 `_loadVipCount`（不阻塞起播，代次校验） |
| 抖音 / 快手 | 在线观众 | 无贵宾口径：`LiveRoom.vipFigureValue` 回退并发在线人数（抖音仅 `onlineViewers`，快手 `onlineViewers` / `watching`），无数据则隐藏；与已有指标数值相同时去重不重复展示 |

- 模型：`LiveRoom.vipCount`（不持久化快照）、`vipFigureLabelKey`（`room_info_vip_guest/guard/online`）、`vipFigureValue`；`LiveMessage` 新增 `LiveVipCount`；`LivePlayController.updateRuntimeAudience` 处理 `LiveVipCount`。
- UI 展示位置：播放页信息栏（`热度 482.2万 · 贵宾 1.7万` / `热度 58.1万 · 舰长 936`，`ResolutionsRow` 改 `Expanded` 防溢出）、直播间信息 tab（`LiveRoomInfoPage` 包 `Obx`）、长按画面 OSD、TV 信息卡。
- 实测（手机，12-22）：斗鱼房间 6979222 贵宾 1.7万；B站房间舰长 936；虎牙房间贵宾 9639。
- 未专门验证：抖音/快手回退在线观众；平板、电视装含此改动的包后的展示。

### 2.2 置顶标记改橙色图钉徽标（手机截图通过）

- `room_card.dart`：`LiveDurationBadge` 去掉 `pinned` 参数与「已置顶」文字拼接；新增 `PinBadge`（橙色 `#FF9800` 圆形底 + 白色 `Icons.push_pin_rounded`，dense 26 / 普通 30，`Semantics` 带 `room_pinned_badge`）。
- 卡片左上角改为 `Row(PinBadge, 间距 4, LiveDurationBadge)`：解决「已置顶 · 斗鱼 · 12小时59分」过长顶出卡片；置顶但关闭时长/缺开播时间时只显示图钉。
- TV 卡片原本就是独立「置顶」chip，未改。

### 2.3 关注页四状态标签窄屏自适应（手机截图通过）

- `favorite_page.dart`：`compactStatusTabs = constraint.maxWidth <= 600`。
  - 窄屏（手机）：TabBar 移到 `AppBar.bottom` 整行四等分（`isScrollable: false` + `tabAlignment: TabAlignment.fill` + `labelPadding: horizontal 4`），title 改为 `favorites_title`（关注），`toolbarHeight: 48`；
  - 宽屏（平板/桌面）：保持原 `AppBar.title` 居中滚动 TabBar。
- 新增 `_StatusTab`：`Tab(child: FittedBox(scaleDown, Text(maxLines:1)))`，系统大字体/极窄屏自动缩小不溢出。
- 手机新包确认：标题「关注」+ 四个标签完整显示。

### 2.4 液态玻璃底栏圆角外方形溢出修复（手机截图通过）

- 现象：开启液态玻璃底栏后胶囊圆角外四角仍有方形模糊玻璃。
- 根因：手机/平板日志 `liquid glass: shader filter unsupported on this backend`，走磨砂降级路径：`BackdropFilter` 的 blur 输出铺满整个 `Offset.zero & size` 矩形，`_paintFallback` 只画圆角 tint。
- 修复：`liquid_glass_bar.dart` `RenderLiquidGlass.paint` 磨砂分支改用 `context.pushClipPath` 把 BackdropFilter 输出裁成胶囊 RRect（新增 `_clip` LayerHandle 复用并在 `dispose` 释放）；shader 路径保持 `inflate(_margin)` 矩形 clip（shader 自己按胶囊 SDF 输出 alpha）。
- 验证：手机（小米 houji 23127PN0CC）装 arm64 release 截图确认圆角外恢复清晰卡片。支持 shader 的设备路径未验证。

### 2.5 已回退 / 已评估未动代码

- 设置页过渡方向：曾把 `RoutePath.kSettings` 改为 `Transition.leftToRightWithFade`（从左向右滑入），用户反馈不好看 → **已回退**（`app_pages.dart` 无差异），回到全局 `Transition.native`。
- **UI 轻快化（PiliPlus 风格）评估**（12-24，只评估未动代码）：克隆 `E:/codex/_research/piliplus`（proItheus/PiliPlus，Flutter 3.47.8 + `material_ui`，GPL-3.0，1357 dart 文件 / 45 万行）。
  - PiliPlus 轻快要点：`Style` token（间距 8/12、图片圆角 10、卡片 12、顶栏 52、按钮 `VisualDensity(-2,-1.25)+shrinkWrap`）；AppBar 左对齐 16px；Card elevation 1 + 透明阴影；FloatingNavigationBar 64 高圆角 32；`material_ui` 新组件（`year2023: false` 进度/滑块、Switch 带 done、shrinkWrap）；设置页平铺紧凑 ListTile；骨架屏/折叠顶栏/emphasized 曲线。
  - 我们现状：card 16 / 设置卡片 20 / 弹窗 24–26 圆角，FAB/菜单 elevation 6–8，AppBar 居中 titleLarge 20，设置项 t15 w600 + 图标 22，`NoSplash`、Zoom 转场、无骨架屏。迁移面：78 个 Scaffold 文件、67 处 AppBar、284 处 `BorderRadius.circular`、241 处 `AppTextStyles`、127 处设置项、22 个设置页、live_play 15.2k 行。
  - 结论：**方案 A**（改 `theme.dart` + `widget_extensions.dart` + `room_card.dart` + `app_text_styles.dart` 全局 token，约 1–2 天）→ 观感认可后再 **方案 B**（组件级，5–8 天）；不建议全量引入 `material_ui` 迁移 import（第三方包类型冲突，2–3 周）；`material_ui 1.14.0` 要求 Dart ^3.13 / Flutter >=3.47.0（本项目 3.47.0 / Dart 3.13 兼容）。用户 12-25 决定**外观先不改**。

## 3. 环境、构建与验证

- Flutter：`E:/codex/tools/flutter/bin/flutter.bat`（**3.47.0**，见 `.fvmrc`）；dart：`E:/codex/tools/flutter/bin/cache/dart-sdk/bin/dart.exe`；也可 `$env:PURE_LIVE_FLUTTER` + `tool/flutterw.ps1`
- 静态分析：`flutter.bat analyze lib/` → **零 error**，约 62 条存量 warning/info（不要试图全清）
- 单测：**本机 `flutter test` 跑不起来**（`dart_quickjs` 原生构建缺 MSVC `stdio.h`，与业务无关）；纯逻辑验证用 `dart.exe run` 写临时脚本
- 构建：`flutter.bat build apk --release --split-per-abi` → `build/app/outputs/flutter-apk/app-{arm64-v8a,armeabi-v7a,x86_64}-release.apk`
  - 只构建单架构测试包：`flutter.bat build apk --release --target-platform android-arm64 --split-per-abi`
- versionCode 偏移：`--split-per-abi` 自动加 ABI 前缀（arm64 +2000 / v7a +1000 / x86_64 +4000），非 gradle 配置
- 不要用 `tool/publish_local_release.ps1`（上游流程，gh CLI + liuchuancong 仓库），也不要全仓 `dart format .`
- adb：`C:/Users/13017/AppData/Local/Android/Sdk/platform-tools/adb.exe`
  - 设备 IP/端口会漂：`adb mdns services` 发现（`_adb-tls-connect._tcp` 是连接端口，`_adb-tls-pairing._tcp` 是配对端口）
  - 首次连接/配对失效：让用户在手机/平板「开发者选项 → 无线调试 → 使用配对码配对设备」给出配对码+端口，`adb pair <ip>:<配对端口> <配对码>`，再 `adb connect <ip>:<连接端口>`
  - 手机（小米 `houji` 23127PN0CC，arm64，12-24 时 `192.168.31.192:35563`）；平板（`piano` 25091RP04C，arm64，12-24 时 `192.168.31.7:38979`）；电视（小米 MiTV-MFTR0，Android 14，**32 位 armeabi-v7a**）：`192.168.31.237:5555`（息屏/重启后需重开「网络调试」）
  - **Git Bash 调 adb pull/shell 远程路径要加 `MSYS_NO_PATHCONV=1`**，否则 `/sdcard/...` 被转成 Windows 路径
- 网络：本机默认代理 `http://127.0.0.1:7350`；NAS 代理 `http://192.168.31.26:7890`
- 研究克隆：`E:/codex/_research/`（`wzgrx`、`sl_fork`、`sl_upstream`、`upstream_pure_live`、`piliplus`）
- 发版脚本历史目录：`E:/codex/_release_284/`（`make_body.py`、`release_284.py`、`release_gitee_284.py`、`release_body.md`）；更早 `_release_283/`

## 4. 发版流程（Android App，以 v2.8.5 为例）

1. `pubspec.yaml` 版本号 +1（`2.8.5+6057`）；`RELEASE_NOTES.md` 顶部加章节；`README.md` 功能列表加【v2.8.5】条目并加「更新记录」条目
2. `flutter analyze lib/` → 构建三架构 APK
3. `git commit`（Conventional Commit）→ `git tag -a v2.8.5` → `git push gitee custom v2.8.5`、`git push github-ssh custom v2.8.5`
4. 发版脚本：复制 `E:/codex/_release_284/` → `E:/codex/_release_285/`，改 `make_body.py` / `release_285.py` / `release_gitee_285.py` 里的 `TAG`、`VERSION` 与资产名（仓库已是 `focuslive`）
   - `make_body.py`：从 `RELEASE_NOTES.md` 抽本节 + 现算 APK SHA-256 → `release_body.md`
   - `release_285.py`：GitHub 建 Release 并上传三个 APK（`FocusLive-X.Y.Z-{abi}.apk`）；`release_gitee_285.py`：Gitee 建发行版（**附件配额满，只写正文，下载走 GitHub 直链**）
   - 凭证从 `git credential fill` 读（不要写进文档/仓库）
5. 核对：GitHub `releases/latest`、Gitee `focuslive/releases/latest`；Gitee 旧路径 `.../purelive/releases/latest` 仍应返回新版本（老客户端检查更新靠它）
6. Release 标题「专注直播 vX.Y.Z · Focus Live」；`release_body.md` 里的 SHA 必须与已上传 APK 一致（生成正文后别再重新构建）
7. 发版后更新 `docs/HANDOVER.md`（HEAD、版本号、版本表、下一对话建议）并提交推送

## 5. 服务端（NAS / 云 / Windows 绿色包）

- 源码：`nas/server/src`（TS，Fastify）、`nas/webui/src`（Vue3）；数据加密/同步/弹幕代理都在服务端
- 发布节奏：**三端不跟每个 App 小版本**，只在大功能或平台取流协议变更时统一发版
- 部署：
  - 飞牛：应用中心手动安装 `focuslive.fpk`（覆盖升级，`appname=purelive` 未变，数据保留）
  - Docker / 云：`git pull && cd nas/deploy && docker compose up -d --build`（服务名/容器名仍是 `purelive`，镜像名 `focuslive-nas`；本机无 docker 未验镜像）
  - Windows 绿色包：`E:/codex/focuslive-portable/focus_live_portable/`（解压双击 `启动.bat`）
- 构建产物：`bash nas/fnos/build_fpk.sh` → `nas/fnos/focuslive.fpk`（产物不入库）；`bash nas/portable_build.sh` → `E:/codex/focuslive-portable/`；WebUI `cd nas/webui && npm run build`；服务端 `cd nas/server && npm run build`
- 本地冒烟：`PORT=18090 PURE_LIVE_DATA_DIR=<dir> PURE_LIVE_WEBUI_DIR=<dir> node nas/server/dist/index.js`，curl `/api/health`、`/api/sites/bilibili/rooms/189382/play-urls?quality=原画`
- 坑：Fastify `setErrorHandler` 必须在 `app.register(...)` **之前**；`build_fpk.sh` 不能用 `rm -rf app/server`（触发安全拦截），已改覆盖式同步；repack 用仓库内临时目录（Windows `mktemp -d` 带盘符 tar 不认）
- 服务端 1.0.2 已同步：B站三级兜底（WBI→免签→不限档）+ 限制分类 + play-gateway + `accept_qn` 并集；斗鱼游客兜底 + ws `expire=0`；抖音 ttwid 注册接口；虎牙 gid 四态 + 4K/HDR 剔除；WebUI 取流错误直出

## 6. 改名（2026-12-13）现状

- 已改：仓库 `superxyline/focuslive`、fpk 显示名 `Focus Live 直播`、Docker 镜像 `focuslive-nas`、服务端包名 `focus-live-nas-server`、WebUI 标题「专注直播 Web · Focus Live」、CI 产物名 `FocusLive-*`、检查更新地址 `gitee.com/superxyline/focuslive`、fpk/zip 产物名 `focuslive-*` / `focus_live_portable_*`
- **故意保留（勿动）**：Dart 包名 `pure_live`、`com.superxyline.purelive`、fpk `appname=purelive`、同步协议 `app:'pure_live'`、`PURE_LIVE_*` 环境变量、Docker 服务/容器名 `purelive`、本地目录 `E:/codex/pure_live`
- 改名改了就是新应用或会破坏老用户升级

## 7. 关键代码索引

| 模块 | 位置 |
| --- | --- |
| 主题/文字样式/设置项构建 | `lib/common/style/{theme,app_text_styles}.dart`、`lib/common/widgets/widget_extensions.dart` |
| 设置控制器（Hive 持久化 + 备份/恢复） | `lib/common/services/settings/*.dart`（danmaku / player / app / font / volume / favorite_room 等） |
| 房间卡片 / 置顶图钉 / 开播时长角标 | `lib/common/widgets/room_card.dart`（`PinBadge`、`LiveDurationBadge`） |
| 平台主题色 | `lib/common/widgets/platform_accent.dart` |
| 关注页（四状态标签/站点标签/隐藏空站点） | `lib/modules/favorite/favorite_page.dart`、`favorite_controller.dart` |
| 关注刷新并发池 | `lib/modules/favorite/favorite_controller.dart`、`lib/tv/pages/tv_home_page.dart` |
| 首页（手机底栏/平板侧栏/液态玻璃） | `lib/modules/home/{mobile_view,tablet_view}.dart`、`widgets/liquid_glass_bar.dart`（shader `shaders/liquid_glass.frag`） |
| 播放页 / 播放器控制 | `lib/modules/live_play/widgets/live_play_page.dart`、`video_player/video_controller.dart`、`video_controller_panel.dart` |
| 弹幕渲染（flame_barrage 子包） | `plugins/flame_barrage/`、`lib/modules/live_play/widgets/video_player/video_controller_panel.dart`（`FlameBarrageWidget`） |
| 弹幕设置页 / 弹幕列表 / 礼物卡 / SC 卡 | `lib/modules/live_play/widgets/danmaku_settings_page.dart`、`danmaku_list_view.dart`、`danmaku_message_actions.dart` |
| 弹幕控制器 / 重复合并过滤 | `lib/modules/live_play/controllers/danmaku_controller.dart`、`repeated_danmaku_filter.dart` |
| 弹幕平台解析（含贵宾数/礼物） | `lib/core/danmaku/{bilibili,douyu,huya,douyin,kuaishou}_danmaku.dart`、`huya_gift_catalog.dart`、`douyu_gift_catalog.dart` |
| 礼物 emoji 兜底 | `lib/common/utils/gift_emoji.dart` |
| 定时关闭 | `lib/modules/live_play/controllers/timer_controller.dart`、`widgets/room_timer_dialog.dart` |
| 自动换台 | `lib/modules/live_play/controllers/live_play_controller.dart`（`autoNextRoom` 逻辑）、`player_settings_controller.dart` |
| 截图保存（MediaStore 通道） | `lib/common/services/screenshot_save_service.dart`、`android/app/src/main/kotlin/com/superxyline/pure_live/MainActivity.kt`、`video_controller.dart` |
| 按房间记忆音量 | `lib/player/core/live_room_volume_manager.dart`、`lib/modules/live_play/widgets/video_player/video_controller.dart` |
| 观众指标/贵宾数模型 | `lib/common/models/live_room.dart`、`live_message.dart` |
| B站取流/限制分类/play-gateway/舰长数 | `lib/core/site/bilibili_site.dart`（测试 `test/bilibili_play_gateway_test.dart`） |
| 斗鱼取流/续期/FLV 中继 | `lib/core/site/douyu_site.dart`、`lib/core/site/douyu/douyu_utils.dart`、`douyu_flv_relay.dart` |
| 虎牙 / 快手 / 抖音取流 | `lib/core/site/{huya,kuaishou,douyin}_site.dart` |
| 抖音搜索（a_bogus 移植） | `lib/core/site/douyin/douyin_search.dart`、`douyin_search_sign.dart`（与 simple_live fork 同源，APACHE-2.0） |
| 播放内核 | `lib/player/adapters/media_kit_adapter.dart`（截图 `capturePng` / 灰度 `captureGrayFrame`） |
| TV 播放页（弹幕零重叠/去重/信息卡） | `lib/tv/pages/tv_play_page.dart`（`_pickLane` / `_onMessages`） |
| TV 设置页 / 主页 | `lib/tv/pages/tv_settings_page.dart`、`tv_home_page.dart` |
| 更新检查与弹窗 | `lib/common/utils/update_checker.dart`、`lib/common/widgets/update_available_dialog.dart` |
| 路由/转场 | `lib/routes/app_pages.dart`（全局 `defaultTransition: Transition.native`，Android 主题 `ZoomPageTransitionsBuilder`） |
| 服务端取流 | `nas/server/src/sites/{bilibili,douyu,huya,douyin,kuaishou}.ts`、`nas/server/src/index.ts` |
| 服务端 WebUI 播放页 | `nas/webui/src/pages/Room.vue` |

## 8. 已知限制 / 待验证 / 待办

### 待实机回归（下一包）
- **未发版 4 项**：平板/电视装含 v2.8.5 改动的包回归（图钉、四标签宽屏不变、TV 信息卡贵宾数、液态玻璃竖栏）；抖音/快手回退在线观众；超大字体的四标签显示；支持 shader 设备的玻璃路径
- **v2.8.4 遗留**：电视端完整回归（贵宾数/图钉/玻璃/弹幕表情）；手机/平板液态玻璃按压缩放、自动换台真实关播场景
- **v2.8.2 / v2.8.3 遗留**：关注列表下播是否及时消失、整体刷新速度、直播间关弹幕后再开、B站游客原画能否播/能播多久、TV 弹幕零重叠视觉、更新弹窗「忽略此版本」真机持久化

### 平台限制
- **B站「迷影社」545007**：`all_special_types` 含 1、`is_sp=1`、`playurl=null`，是**大会员专属**，App 只负责提示；登录大会员能否播未验证（本地无大会员 cookie）
- **抖音搜索**：游客只给 ttwid 仍返回 `status_code=2483 请先登录`，需网页登录完整 Cookie；原生搜索仍可能被风控（`verify_check`），App 提示并用「用网页搜索抖音」兜底；**主播搜索未做**（`searchAnchors` 仍 throw）；「搜索授权」Cookie 用途拆分未做（评估过 `sunset-L/dart_simple_live_fork`，决定暂不做）
- **服务端差距**：抖音 720p 网页兜底（播放器侧，不适用）、斗鱼登录态自动续期（LTP0）未实现、虎牙用 `sFlvAntiCode` 而非 TUP；Docker 镜像未本地验证

### 明确不做 / 已否决
- 主播开播提醒（用户明确不做；通知基建有三缺口：Android 13+ 权限、`cancelAll` 误伤、点击回调）
- Rust 重写（12-20 评估：不全量重写；Flutter UI + `flutter_rust_bridge` 纯函数内核运行效率≈无提升，仅服务端共用核心才划算；未动代码）
- 全量引入 `material_ui` 迁移（评估结论：不推荐，见 2.5）

### 安全
- 旧交接文档（已删、从未入库）里出现过明文 Gitee token，若该 token 仍有效建议吊销重置；仓库/文档里不要再写任何 token

### 上游 / fork 巡检（12-19）
- 上游 `liuchuancong/pure_live` 12 月只有两条 macOS 修复
- `wzgrx/PureLive` 新分支 `feat/live-translate` 是实时字幕/翻译设计（架构不同，不能直搬，可做将来参考）
- 上游 `simple_live` / `wzgrx` 的 B站 play-gateway 思路已吸收；`gid` 四态、4K HDR、斗鱼 ws `expire=0` 已在服务端实现

### 需求池（未动手）
- 抖音主播搜索、搜索授权 Cookie 隔离、B站大会员登录后验证迷影社
- 绿色包 / FPK 服务端后续更新（当前 1.0.2）
- UI 轻快化（PiliPlus 风格，可选方案 A 1–2 天 / 方案 B 5–8 天，用户 12-25 暂缓）

## 9. 下一对话建议

1. **发 v2.8.5**（带上工作区 4 项未发版功能）：升 `2.8.5+6057`、补 `RELEASE_NOTES.md` / `README.md`、`flutter analyze lib/`、构建三架构 APK、commit + tag + 双远端推送、复制 `_release_284/` → `_release_285/` 发版
2. 装机回归：平板、电视装新包（电视需先重开网络调试）；重点 TV 信息卡贵宾数、平板图钉/四标签宽屏不变、抖音/快手在线观众、玻璃竖栏
3. 可选：UI 轻快化方案 A（改全局 token 看观感，1–2 天）

## 10. 协作约定

- 中文回复；提交前跑 `flutter analyze lib/`；提交保持单一主题
- **用户要求：除非明确要求，不要主动用 adb 模拟点击/截图做自动测试**；装机命令可以按需执行
- 用户偏好直接动手出结果，先查证再下结论；涉及删除/改名/发版先确认范围
- 每完成一个功能，更新 `docs/HANDOVER.md` 与项目记忆 `E:/codex/.workbuddy/memory/YYYY-MM-DD.md`
