# Focus Live（专注直播）交接文档

> 更新：2026-12-28。新对话请先通读本文。
> 旧文档（`docs/` 下的 `README.md`、`BUILD_AND_RELEASE.md`、`PLATFORM_COMPATIBILITY.md`、`PERFORMANCE.md`、`TV_MODE_PLAN.md`、`WEBDAV.md` 等上游/历史文档）已于本次清理删除；本文是唯一交接文档，已吸收仍有效的关键信息。

## 0. 一句话现状

- 仓库：`E:/codex/pure_live`，分支 **`custom`**，远端 **`superxyline/focuslive`**（Gitee remote `gitee`、GitHub remote **`github-ssh`**）
- 最新 tag **`v2.8.5`**（`eb887bd59`，2026-12-26 已发 GitHub + Gitee）；其后的提交只是本文档的更新
- 版本：`pubspec.yaml` = **`2.8.5+6057`**；下一版应为 **`2.8.6+6058`**
- App 显示名 **专注直播 / Focus Live**；Android 包名 **`com.superxyline.purelive`**（不改）；Dart 包名 `pure_live`（不改）
- 平台：B站 / 斗鱼 / 虎牙 / 抖音 / 快手；一套 APK 三套 UI（手机 / 平板 / 电视）
- 服务端 `nas/`：Node/Fastify + Vue3，**1.0.2** 已挂在 v2.8.2 Release（三端只随大功能更新）
- **工作区干净，无未发版改动**。v2.8.5（2026-12-26）带走了第 2 节 8 项改动：2.1–2.4 手机实测通过；2.8 音量增强修复平板实测通过；**2.5 音量键同步 / 2.6 刷新提速 / 2.7 卡片动画只过了 `flutter analyze lib/`（零 error，61 条存量 warning/info），平板装了含改动的包但没有专门回归，手机 / 电视未装**
- **未发版（待 v2.8.6）**：提交 `0f90ee0fb` —— B站直播间粉丝牌与高能榜（弹幕/醒目留言显示粉丝牌、进房自动佩戴、高能榜弹窗），详见 1.1；未打 tag、未构建发版

## 1. 版本历史

| 版本 | 提交 / tag | 要点 |
| --- | --- | --- |
| **v2.8.5** | `eb887bd59` / `v2.8.5` | 音量增强在安卓 / 电视不生效修复（libmpv 无 alimiter，改读回核对 + mpv 软件音量兜底）、音量键与软件音量同步（系统音量 × 内核增益）、关注刷新再提速（B站 / 斗鱼批量接口、回前台 15s、重按关注页签刷新、虎牙防缓存、失败房间冷却）、关注卡片出入场动画、斗鱼 / 虎牙贵宾 + B站舰长 + 抖音 / 快手在线观众、橙色图钉徽标、关注页状态标签窄屏四等分、液态玻璃底栏磨砂裁胶囊 |
| v2.8.4 | `4cc94afe7` / `v2.8.4` | 弹幕样式扩展/增强/TV 表情、自动换台、定时关闭增强（全屏顶栏入口+角标点击关闭）、截图进系统相册 `Pictures/FocusLive`（MediaStore 原生通道）、斗鱼/虎牙礼物真实图标、斗鱼 `gfid=0` 背包道具 emoji 兜底、礼物/SC 平台主题色、平台页签图标/隐藏空站点/搜索只看已关注、按房间记忆音量修复、更新弹窗忽略修复、平台页签银白条与弹幕列表灰块修复 |
| v2.8.3 | `d0a90dabe` / `v2.8.3` | B站 play-gateway `try_look=1` 游客原画兜底；TV 弹幕零重叠（无空车道宁丢不叠、同文本 6 秒去重）；检查更新/关于地址切 `focuslive` |
| v2.8.2 | `59bd8ed48` / `v2.8.2` | 关注「已开播」刷新合并为单通道并发池（三端）；房间「画面弹幕」开关改本地状态；B站平台限制分类提示；斗鱼续期加固；摘除空壳页大小选择器 |
| v2.8.1 | `63d5f89a2` / `v2.8.1` | 分页并发竞态根治（代次+同步占位）；斗鱼分页 40→120 |
| v2.8.0 | — | 改名专注直播；抖音游客 ttwid 注册接口 + 搜索 cursor 翻页；斗鱼过滤轮播/游客兜底；PiP 两段式 |

- **v2.8.2 的 5 个 Release 资产**：3 个 APK + `focuslive-1.0.2.fpk` + `focus_live_portable_1.0.2.zip`（服务端 1.0.2）。
- **v2.8.3 / v2.8.4 / v2.8.5 只有 3 个 APK**（服务端无改动）。
- v2.8.5 更新日志完整版在根目录 `RELEASE_NOTES.md` 顶部；README 也有【v2.8.5】条目与「更新记录」章节。

## 1.1 未发版功能（待 v2.8.6）：B站直播间粉丝牌与高能榜

提交 `0f90ee0fb`（2026-12-27，未打 tag、未发版；`pubspec` 仍 `2.8.5+6057`）。**只改 B站，其他平台直播间不动**。

### 1.1.1 聊天区显示粉丝牌（平板截图验证通过）
- `lib/core/danmaku/bilibili_medal.dart`：统一解析三种 B站牌子结构 —— 弹幕新版 `info[0][15].user.medal`（带 v2 渐变配色）、弹幕旧版 `info[3]` 数组回退、礼物/醒目留言/榜单的 `medal_info`（字段两套命名混用都兼容）。
- `lib/common/models/live_message.dart`：新增 `LiveMedal`（name/level/渐变起止色/等级底色/边框色/文字色/是否点亮/大航海等级/主播 uid/勋章 id）；`LiveMessage.medal`；`LivePlayController` 的 `rebuildMessageAsLocal` / `insertLocalDanmaku` 透传 medal。
- `lib/common/widgets/fans_medal_badge.dart`：`FansMedalBadge`（B站样式「牌子名 | 等级」胶囊，优先平台 v2 渐变配色，无配色用默认蓝紫，未点亮置灰，牌子名斜体）。
- `lib/modules/live_play/widgets/danmaku_list_view.dart`：弹幕列表每条消息前显示 `FansMedalBadge`（`Row` 包文字，不做 WidgetSpan）；`SuperChatCard` 用户名前显示粉丝牌。
- 开关：`danmaku_settings_controller.dart` 新增 `showFansMedal`（默认 **true**，接入备份/恢复），设置页「弹幕设置 → 粉丝牌（B站）→ 聊天区显示粉丝牌」。

### 1.1.2 进房自动佩戴粉丝牌（接口按社区脚本实现，未确认触发）
- 开关 `autoWearFansMedal`（默认 **false**，接入备份/恢复）：设置页「弹幕设置 → 粉丝牌（B站）→ 进房自动佩戴粉丝牌（需登录，会改变全站佩戴）」。
- `lib/core/site/bilibili_site.dart`：
  - `getUserMedalInfo(LiveRoom detail)`：`fans_medal_info?target_id=<主播uid>` 查该主播名下我的牌子（`has_fans_medal` / `my_fans_medal` / `medal`）；`getInfoByUser?room_id=<真实房间号>&from=0&not_mock_enter_effect=1` 查当前全站佩戴 `data.medal.curr_weared.target_id / medal_id`。未登录（无 cookie / uid<=0）返回 null。
  - `wearFansMedal(medalId)`：表单 `medal_id` + `csrf` + `csrf_token` + `visit_id`（csrf 取 cookie `bili_jct`），先试 `xlive/web-room/v1/fansMedal/wear`，失败再试 `xlive/app-ucenter/v1/fansMedal/wear`。
- `lib/modules/live_play/controllers/live_play_controller.dart`：进房详情就绪后异步 `_autoWearFansMedal`（仅 B站 + 开关开 + 登录 + 名下有该主播牌子 + 当前佩戴的不是该主播牌子时佩戴；成功 Toast `fans_medal_worn`，失败只记日志；按 `platform:roomId` 去重，详情刷新不重复请求）。
- 接口选型依据：Bilibili-API-collect（`fansMedal/wear`）与油猴脚本「B站直播|粉丝牌面板+进房自动换牌」（`fans_medal_info` + `getInfoByUser`）。**注意**：平板账号在测试房间（EdmundDZhang 5050）是否持有该主播牌子未知，未确认实际触发佩戴。

### 1.1.3 高能榜（平板实测弹窗与日榜切换通过）
- `lib/common/models/live_rank.dart`：`LiveRankType`（online_rank/contribution_rank、daily_rank/today_rank、weekly_rank/current_week_rank、monthly_rank/current_month_rank）、`LiveRankEntry`、`LiveRankList`。
- `lib/core/site/bilibili_site.dart`：`getContributionRank(detail, type, page, pageSize)` → `xlive/general-interface/v1/rank/queryContributionRank`（`ruid/room_id/page/page_size/type/switch/platform=web/web_location=444.8`；游客可用，实测 code 0；解析 `item`、`count`、`count_text`、`tips_text`、`own_info`、`uinfo.base` 名字颜色/头像、`medal_info`、`guard_level`）。
- `lib/modules/live_play/widgets/live_rank_dialog.dart`：`showLiveRankDialog` + `LiveRankDialog`（4 个页签按需请求；榜单人数用 `count_text`，为空时回退 `count`，再回退 `items.length`；显示自己名次、舰长/提督/总督标签、粉丝牌、分数）。
- `lib/modules/live_play/widgets/live_room_info_page.dart`：`_hasContributionRank` 仅 `platform == bilibiliSite` 时显示「高能榜 >」入口 chip（弹幕区「直播间信息」tab 与长按房间卡片的信息弹窗共用 `LiveRoomInfoView`）。
- 翻译键（zh/en 各 +18）：`rank_entry/rank_online/rank_daily/rank_weekly/rank_monthly/rank_people/rank_guard_captain/rank_guard_commander/rank_guard_governor/rank_load_failed/fans_medal_worn/fans_medal_group/show_fans_medal/show_fans_medal_hint/auto_wear_fans_medal/auto_wear_fans_medal_hint`。

### 1.1.4 验证状态
- 平板实测（2026-12-27）：B站直播间弹幕列表正常显示粉丝牌；信息页「高能榜」入口正常；高能榜弹窗正常（高能榜 9583 人、粉丝牌 + 舰长标签 + 分数），切日榜加载正常；弹幕设置页「粉丝牌（B站）」分组两个开关显示与切换正常；斗鱼直播间不显示粉丝牌（符合只改 B站）。
- `flutter analyze lib/`：**零 error**，61 条存量 warning/info。
- 2026-12-28 用户要求只改代码、不操作平板：之后的小修（`csrf` trim、榜单人数兜底）未再实机验证、未重新构建发版。

## 2. v2.8.5 新增功能（已发版，留作实现细节参考）

以下 8 项（2.1–2.8）已随 v2.8.5 提交（`eb887bd59`）并发版，保留实现细节供后续维护。涉及文件：

```
assets/translations/{en,zh}.json        lib/core/danmaku/{douyu,huya}_danmaku.dart
lib/common/models/{live_message,live_room}.dart   lib/core/site/{bilibili,douyu,huya}_site.dart
lib/common/widgets/room_card.dart       lib/modules/favorite/favorite_page.dart
lib/core/interface/live_site.dart       lib/modules/favorite/favorite_rooms_refresher.dart（新增）
lib/modules/home/home_page.dart         lib/modules/home/widgets/liquid_glass_bar.dart
lib/modules/favorite/{favorite_controller,room_grid_view}.dart
lib/modules/live_play/controllers/live_play_controller.dart
lib/modules/live_play/widgets/{live_play_page,live_room_info_page}.dart
lib/modules/live_play/widgets/video_player/video_controller.dart   lib/player/adapters/media_kit_adapter.dart
lib/tv/pages/{tv_play_page,tv_home_page}.dart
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

### 2.5 移动端软件音量与音量键同步（v2.8.5；平板装了含改动的包，音量键跟随等未专门回归）

用户反馈「软件音量和手机按键音量不同步」。`video_controller.dart` 的音量回调整体重写：

- **根因**：旧回调用「与 `currentVolume` 相差 < 0.01 就当回声忽略」的固定阈值——系统音量是按档位取整的，档位细的设备（蓝牙绝对音量等）音量键一下的变化比阈值还小，被整个吞掉，App 音量不动、下次设置又把系统值拉回去；手势给的连续值（52%）与系统实际档位（53.3%）不一致；开音量增强时 150% 按一下音量减直接掉到 93%（内核增益归 1）。
- **现在**：移动端软件音量 = `_systemVolume`（系统层）× `_kernelGain`（内核增益）。回声按「App 刚设置过 + 500ms 时间窗」判定（增益段还校验回声在最大档），回声只做档位校正；音量键 / 系统面板调整走 `_handleSystemVolumeAdjusted`，保住增益比例（150% → 140%），并弹播放器自己的音量提示（系统面板已被 `showSystemUI=false` 屏蔽）。
- **进房采纳按键值**：离开播放页时记下系统音量（静态 `_systemVolumeAtLastExit`），下次进房若发现系统音量变了（用户在列表页用音量键调过），沿用新值并写回房间记忆，不再被记忆音量 / 默认音量覆盖。全局静音时不采纳。
- 插件从第二个房间起不会重新发初始值，所以注册监听后 200ms 回读一次系统音量做校正（`_syncSystemVolumeLater`）。
- 涉及插件 `volume_controller` 3.7.1：`setVolume` 按 `round(v × max)` 取整档位，监听靠 `VOLUME_CHANGED_ACTION` 广播 + ContentObserver，App 自己的设置也会收到回调。
- 🔴 待真机验证：音量键按下 App 音量提示是否跟随、是否与系统音量面板重复出现；蓝牙耳机；开关音量增强；进房时按键值采纳是否符合预期。

### 2.6 已开播状态刷新提速（v2.8.5；批量接口已实测，App 内刷新效果未专门回归）

用户反馈「已开播状态刷新还是慢」。调研结论（子代理通读上游 liuchuancong/pure_live、wzgrx/PureLive、dart_simple_live 上游与 sunset-L fork、PiliPlus + GitHub）：**只有 wzgrx 用了批量接口**，没有任何项目用推送或优先级排序；上游 / wzgrx 回前台门槛 15s、失败房间 5 分钟冷却、重新进关注页即刷新；Simple Live 按平台交错排队。落地：

| 改动 | 位置 |
|---|---|
| **B站批量**：`POST room/v1/Room/get_status_info_by_uids`，JSON 体 `{"uids":[…]}`（表单 / 查询串形式都返回 invalid params），≤100 个房间 1 个请求，带回状态 / 标题 / 封面 / 头像 / 人气 / 开播时间 / 分区。本地没存 `userId` 的旧收藏走单房间详情，那条路会补上 `userId`。实测 9 个房间 0.13s（逐房间是每房 2 个请求） | `BiliBiliSite.getRoomDetailsBatch`、`_roomFromStatusInfo` |
| **斗鱼批量**：`GET wgapi/live/webbackends/hoverRoomInfo?rids=a,b,c`，≤20 个房间 1 个请求。接口不带 `videoLoop` / 头像 / 开播时间 / 分区，**只采信 `showStatus=2`（未开播）的行**；开播（1）/ 状态不明（0）/ 轮播录播 / 外部直播的行逐房间走 betard（wzgrx 实测过批量标开播、详情是轮播的房间） | `DouyuSite.getRoomDetailsBatch`、`_offlineRoomFromHover` |
| **批量接口能力接口** `BatchRoomSite`：不并进 `LiveSite`（各站点是 `implements LiveSite`，往基类加成员每个站点都得补） | `lib/core/interface/live_site.dart` |
| **共用刷新器** `FavoriteRoomsRefresher`：批量通道 + 并发池并行，批量失败 / 未覆盖的落回并发池；并发池按平台交错排队；失败房间 5 分钟冷却（手动下拉 / 双击页签不受冷却）；流式产出，本地字段（备注 / 标签 / 开播时间兜底）在刷新器里统一保留。手机 `FavoriteController._refreshRooms` 与电视 `tv_home_page._refreshFavoriteDetails` 都改为消费这个流（电视原先用快照整体覆盖写回，现改为合并进最新收藏） | `lib/modules/favorite/favorite_rooms_refresher.dart` |
| **触发时机**：回前台门槛 60s → **15s** + 450ms 防抖；**重新点「关注」页签**（本来就在这一页）数据超过 15s 没刷过就刷新一次（双击仍无条件刷新）；定时刷新也走同一入口 | `FavoriteController.refreshIfStale`、`home_page.dart onDestinationSelected` |
| **虎牙防缓存**：`profileRoom` 加 `_=<毫秒时间戳>` + `Cache-Control/Pragma: no-cache`（边缘节点约 30 秒公共缓存，wzgrx 同款） | `huya_site.dart getRoomDetail` |
| **无变化不重建**：刷新 flush 时当前筛选结果与上次是同一批对象就跳过 `assignAll` | `applyLocalFilter(skipIfUnchanged: true)` |

- 请求量对比（B站 60 + 斗鱼 40、其中斗鱼 8 个在播）：旧 = 60×2 + 40 = 160 个请求；新 = 1 + 2 + 8 = 11 个。
- 🔴 待真机验证：B站批量在有登录 Cookie 下是否稳定；斗鱼只认未开播行后「开播」是否仍及时；虎牙 / 抖音 / 快手房间仍逐个刷新的总耗时；电视端刷新后列表正常。
- 未做（可选）：虎牙 / 抖音 / 快手没有批量接口；`getRoomBaseInfo?req_biz=web_room_componet&room_ids=` 是文档里的另一个 B站批量接口，实测返回 -400 未采用。

### 2.7 关注页卡片出入场动画（v2.8.5；未专门回归）

用户反馈「更新直播间状态时首页的直播间卡片会突兀出现或消失」。

- 只对**数据更新**带来的增删做动画（开播 / 下播、关注 / 取消关注）；切页签、换筛选换出来的是另一批卡片，硬切不动画。冷启动、切回页面重建也不动画。
- **出现**：在自己格子里淡入 + 从 92% 轻微放大，220ms；**消失**：按消失前的下标放回原位淡出缩小，180ms 后其余卡片归位。不动布局；动画结束后包装层直接返回卡片本身，不留图层 / ticker；系统「移除动画」开启时跳过。
- 控制器侧：`applyLocalFilter(animated: true)` 时计算增删并发布 `FavoriteListChange`（revision / 发布时间 / inserted / removed{房间, 原下标}）；筛选 / 排序切换传 false。刷新收尾的重算传 `publishChange: false`，避免覆盖掉刚发布的带增删信息的那条。
- 组件侧：`RoomGridView` 改为 StatefulWidget，消费变化记录（`_applyChange`）、维护淡出集合 `_leaving` 与淡入集合 `_enteringKeys`（1 秒后清空，滚出缓存区再滚回来不重复淡入），`_RoomCardTransition`（`TickerProviderStateMixin`，入场离场各建一个 controller）做实际的淡入淡出。
- 🔴 待真机验证：开播 / 下播时动画观感；多列网格下消失卡片的原位归位；快速连续刷新；平板 / 电视（电视用 `TvRoomCard`，未改）。

### 2.8 音量增强（内核增益）在安卓 / 电视端不生效修复（v2.8.5，平板实测通过）

用户反馈「内核增益音量功能不生效」，授权用平板自动调试。

- **根因**：`MediaKitAdapter.setVolume` 对 >100% 的音量走 `af=…,alimiter=…`（放大 + 0dBFS 限幅），但安卓 / 电视打包的 libmpv（`Predidit/libmpv-android-video-build` **v1.2.7**，mpv v0.41.0-110 / FFmpeg n7.1.3）音频滤镜只编进了 `abuffer / abuffersink / anull / aresample / equalizer / pan / volume`——**没有 `alimiter`，也没有 `loudnorm`**（最新 v1.3.2 同样没有）。media_kit 的 `NativePlayer.setProperty` 不检查 mpv 返回码，滤镜链被拒绝时无声无息：**v2.8.0 ~ v2.8.4 的「音量增强」在安卓 / 电视端从未生效**，「音量均衡」（loudnorm）同理是空操作。
- **修法**（`lib/player/adapters/media_kit_adapter.dart`）：
  - `_syncAf` 写入 `af` 后 `getProperty('af')` 读回核对，缺滤镜时每个滤镜只警告一次（`[MediaKit] 当前播放内核不含 alimiter 滤镜，音量增强限幅 在此平台不可用或已降级`），并记录 `_limiterAvailable`；
  - 没有 alimiter 时 `setVolume` 改走 `_setNativeBoostVolume`：mpv 自带软件音量——`volume` 属性本身允许 >100（增益同为 (volume/100)³），上限受 `volume-max` 限制（默认 130），先把 `volume-max` 抬到 `max(target, 200)` 再设 `volume` 并读回确认；读回不符且上限抬过则按默认值重抬一次（自愈）；进入增益段时记一行 `[MediaKit] native boost volume=… of volume-max=…`；
  - 带 alimiter 的内核（桌面端）仍走限幅路径；回落到 ≤100% 走原 `_player.setVolume`。
- **取舍**：该内核没有限幅器 / 软削波滤镜，>100% 超出 0dBFS 的部分在输出级硬削波——响度确实变大，高增益下大响度内容会失真（200% ≈ +18dB）。要「不破音的放大」只能换带完整 FFmpeg 滤镜的 libmpv（或自编译内核加入 alimiter / loudnorm）。
- **验证**（平板，12-26）：logcat 先出 alimiter 缺失警告，随后 `native boost volume=100.5 → 116.7 → 131.9 → 200.0 of volume-max=200.0`，读回值 = 目标值；App 音量 HUD 显示 132%（橙色增益段）；用户实测响度增大。
- **排查方法备忘**：从 maven 下载 `default-arm64-v8a.jar` 解包 `libmpv.so`，扫描字节串里的滤镜名即可判断内核编了哪些 `af`（`softclip` 字符串是 libplacebo 的色域映射，与音频无关）；平板 `tinycap` 等 HAL 录音工具对 adb shell 用户不可用（不在 audio 组）。

### 2.9 已回退 / 已评估未动代码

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
- 发版脚本历史目录：`E:/codex/_release_285/`（`make_body.py`、`release_285.py`、`release_gitee_285.py`、`release_body.md`，以及更新日志底稿 `notes_section.md` / `commit_msg.txt` / `build_285.log`）；更早 `_release_284/`、`_release_283/`

## 4. 发版流程（Android App，以 v2.8.6 为例）

1. `pubspec.yaml` 版本号 +1（`2.8.6+6058`）；`RELEASE_NOTES.md` 顶部加章节；`README.md` 功能列表加【v2.8.6】条目并加「更新记录」条目
2. `flutter analyze lib/` → 构建三架构 APK
3. `git commit`（Conventional Commit）→ `git tag -a v2.8.6` → `git push gitee custom v2.8.6`、`git push github-ssh custom v2.8.6`
4. 发版脚本：复制 `E:/codex/_release_285/` → `E:/codex/_release_286/`，改 `make_body.py` / `release_286.py` / `release_gitee_286.py` 里的 `TAG`、`VERSION` 与资产名（仓库已是 `focuslive`）
   - 三个脚本可直接由上一版 sed 生成（`2.8.5→2.8.6`、`285→286`），记得把正文里「本版为 … 版」的性质描述改成新版；`release_28x.py` 已带幂等（Release 已存在则复用，上传中断可直接重跑）
   - `make_body.py`：从 `RELEASE_NOTES.md` 抽本节 + 现算 APK SHA-256 → `release_body.md`
   - `release_286.py`：GitHub 建 Release 并上传三个 APK（`FocusLive-X.Y.Z-{abi}.apk`）；`release_gitee_286.py`：Gitee 建发行版（**附件配额满，只写正文，下载走 GitHub 直链**）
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
| 关注刷新（批量通道 + 并发池，手机/电视共用） | `lib/modules/favorite/favorite_rooms_refresher.dart`；批量接口能力 `BatchRoomSite`（`lib/core/interface/live_site.dart`），B站 / 斗鱼实现分别在各自 site 的 `getRoomDetailsBatch` |
| 关注卡片出入场动画 | `lib/modules/favorite/room_grid_view.dart`（`_RoomCardTransition`、`_applyChange`）、`FavoriteListChange`（`favorite_controller.dart`） |
| 移动端音量同步（软件音量 = 系统音量 × 内核增益） | `lib/modules/live_play/widgets/video_player/video_controller.dart`（`_handleSystemVolumeChanged` / `_Echo` / `_Adjusted`、`_resolveEntryVolume`） |
| 关注刷新并发池 | `lib/modules/favorite/favorite_controller.dart`、`lib/tv/pages/tv_home_page.dart` |
| 首页（手机底栏/平板侧栏/液态玻璃） | `lib/modules/home/{mobile_view,tablet_view}.dart`、`widgets/liquid_glass_bar.dart`（shader `shaders/liquid_glass.frag`） |
| 播放页 / 播放器控制 | `lib/modules/live_play/widgets/live_play_page.dart`、`video_player/video_controller.dart`、`video_controller_panel.dart` |
| 弹幕渲染（flame_barrage 子包） | `plugins/flame_barrage/`、`lib/modules/live_play/widgets/video_player/video_controller_panel.dart`（`FlameBarrageWidget`） |
| 弹幕设置页 / 弹幕列表 / 礼物卡 / SC 卡 | `lib/modules/live_play/widgets/danmaku_settings_page.dart`、`danmaku_list_view.dart`、`danmaku_message_actions.dart` |
| 弹幕控制器 / 重复合并过滤 | `lib/modules/live_play/controllers/danmaku_controller.dart`、`repeated_danmaku_filter.dart` |
| B站粉丝牌解析 / 徽章 / 高能榜 | `lib/core/danmaku/bilibili_medal.dart`、`lib/common/widgets/fans_medal_badge.dart`、`lib/common/models/live_rank.dart`、`lib/modules/live_play/widgets/live_rank_dialog.dart`、`lib/core/site/bilibili_site.dart`（`getContributionRank` / `getUserMedalInfo` / `wearFansMedal`） |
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
| 音量增强 / 音量均衡下发（af 读回核对 + mpv 软件音量兜底） | `lib/player/adapters/media_kit_adapter.dart`（`setVolume` / `_syncAf` / `_setNativeBoostVolume`） |
| TV 播放页（弹幕零重叠/去重/信息卡） | `lib/tv/pages/tv_play_page.dart`（`_pickLane` / `_onMessages`） |
| TV 设置页 / 主页 | `lib/tv/pages/tv_settings_page.dart`、`tv_home_page.dart` |
| 更新检查与弹窗 | `lib/common/utils/update_checker.dart`、`lib/common/widgets/update_available_dialog.dart` |
| 路由/转场 | `lib/routes/app_pages.dart`（全局 `defaultTransition: Transition.native`，Android 主题 `ZoomPageTransitionsBuilder`） |
| 服务端取流 | `nas/server/src/sites/{bilibili,douyu,huya,douyin,kuaishou}.ts`、`nas/server/src/index.ts` |
| 服务端 WebUI 播放页 | `nas/webui/src/pages/Room.vue` |

## 8. 已知限制 / 待验证 / 待办

### 待实机回归（下一包）
- **v2.8.5 三项未专门回归（优先）**：音量键同步（2.5）、已开播刷新（2.6）、卡片出入场动画（2.7）——各自的待验证点见对应小节；平板装了含改动的包，手机 / 电视未装
- **v2.8.5 其余 4 项**：平板 / 电视装 v2.8.5 包回归（图钉、四标签宽屏不变、TV 信息卡贵宾数、液态玻璃竖栏）；抖音/快手回退在线观众；超大字体的四标签显示；支持 shader 设备的玻璃路径
- **v2.8.4 遗留**：电视端完整回归（贵宾数/图钉/玻璃/弹幕表情）；手机/平板液态玻璃按压缩放、自动换台真实关播场景
- **v2.8.2 / v2.8.3 遗留**：关注列表下播是否及时消失、整体刷新速度、直播间关弹幕后再开、B站游客原画能否播/能播多久、TV 弹幕零重叠视觉、更新弹窗「忽略此版本」真机持久化

### 平台限制
- **B站「迷影社」545007**：`all_special_types` 含 1、`is_sp=1`、`playurl=null`，是**大会员专属**，App 只负责提示；登录大会员能否播未验证（本地无大会员 cookie）
- **抖音搜索**：游客只给 ttwid 仍返回 `status_code=2483 请先登录`，需网页登录完整 Cookie；原生搜索仍可能被风控（`verify_check`），App 提示并用「用网页搜索抖音」兜底；**主播搜索未做**（`searchAnchors` 仍 throw）；「搜索授权」Cookie 用途拆分未做（评估过 `sunset-L/dart_simple_live_fork`，决定暂不做）
- **安卓 / 电视播放内核滤镜受限**：打包的 libmpv 没有 `alimiter` / `loudnorm`（Predidit v1.2.7 与最新 v1.3.2 同）——音量增强 >100% 为硬削波、音量均衡不生效（见 2.8）；根治需换带完整 FFmpeg 滤镜的内核或自编译
- **服务端差距**：抖音 720p 网页兜底（播放器侧，不适用）、斗鱼登录态自动续期（LTP0）未实现、虎牙用 `sFlvAntiCode` 而非 TUP；Docker 镜像未本地验证

### 明确不做 / 已否决
- 主播开播提醒（用户明确不做；通知基建有三缺口：Android 13+ 权限、`cancelAll` 误伤、点击回调）
- Rust 重写（12-20 评估：不全量重写；Flutter UI + `flutter_rust_bridge` 纯函数内核运行效率≈无提升，仅服务端共用核心才划算；未动代码）
- 全量引入 `material_ui` 迁移（评估结论：不推荐，见 2.9）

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

1. **发 v2.8.6**：带上 `0f90ee0fb`（B站粉丝牌与高能榜，见 1.1），升 `2.8.6+6058`、补 RELEASE_NOTES/README、三架构 APK、tag 双推、复制 `_release_285/` → `_release_286/`
2. **v2.8.5 装机回归**：手机 / 电视装 v2.8.5 正式包（电视装 armeabi-v7a 包，需先重开网络调试），重点：音量键按下 App 音量提示是否跟随、B站 + 斗鱼关注列表刷新是否明显变快、开播 / 下播时卡片动画观感、TV 信息卡贵宾数、平板图钉 / 四标签宽屏不变、抖音 / 快手在线观众、玻璃竖栏
3. 可选：安卓 / 电视音量增强的削波与音量均衡失效——换带完整 FFmpeg 滤镜的 libmpv 或自编译内核加入 alimiter / loudnorm（见 2.8）；换内核前可考虑在设置页把「音量均衡」标注为仅桌面端生效
4. 可选：UI 轻快化方案 A（改全局 token 看观感，1–2 天）；关注页「可见时定时保活刷新」（未做，担心对虎牙 / 抖音 / 快手逐房间请求的频率）

## 10. 协作约定

- 中文回复；提交前跑 `flutter analyze lib/`；提交保持单一主题
- **用户要求：除非明确要求，不要主动用 adb 模拟点击/截图做自动测试**；装机命令可以按需执行
- 用户偏好直接动手出结果，先查证再下结论；涉及删除/改名/发版先确认范围
- 每完成一个功能，更新 `docs/HANDOVER.md` 与项目记忆 `E:/codex/.workbuddy/memory/YYYY-MM-DD.md`
