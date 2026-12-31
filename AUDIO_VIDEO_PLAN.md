# 音视频制作规范与当前状态（2026-12-29 · R49）

## 2026-12-31 · R62 候选

沿用三首获批 OGG 与 31 个 CC0 效果。新增运行时生成的单次陶碗接触音（约 105/405 ms），供短叩和放响，待真人试听或用同器实录替换。脚步、翻页与点击仅占前四个声道，另四个留给动作。酒肆及客房使用木地脚步并共用音乐播放实例，跨楼层不插播街景。Dummy 图形验证只记录总线静音、播放对象和触发帧，不代表物理输出。详见 [R62](docs/R62_HUAIYIN_PRESENTATION_ADVENTURE.md)。

| 类别 | 当前状态 | 后续验收 |
|---|---|---|
| 日常城镇/大地图/战斗 BGM | 三首原创 OGG 已接入。标题、街巷和山野共用街景曲，醉月酒肆和战斗各用一首 | 样曲获玩家认可，正式游玩时的音量、循环接缝与切场待听验 |
| 候选音乐 | `audio_reference/town_moon_over_pavilion.mp3` 被评价偏阴森；`town_huaiyin_morning_market.mp3` 含人声，均未接入 | 不重复采用拒收版本，不用原作音乐；悬疑曲也须另行试听决定 |
| 现有音效 | [AudioManager](scripts/autoload/audio_manager.gd) 登记 31 条 CC0 音效，含操作、脚步、发力与兵器，旧 fanfare 调用转用 loot | 样本获认可。不同地面脚步、起手与命中同步、武器辨识和混音待实听 |
| 开场 | S01–S05 五张正式静帧、镜头平移/字幕及跳过；`video_reference/` S02/S04 MP4 仅候选 | 可选 `.ogv` 转码与真实播放、音视频同步及无视频降级，无需重做合格静帧 |

美术规范见 [ART_PIPELINE.md](ART_PIPELINE.md)，逐项状态见 [资产台账](docs/ASSET_TRACKER.md)；生成或调用收费 API 由制片人授权，夜间验证用 `--audio-driver Dummy` 静音，不改变系统音量。

## R49 标题退出排查

S03 的复现条件为 Godot 4.8 正式版（6b1d9928d），隔离用户目录，`--headless --audio-driver Dummy --verbose` 启动项目默认标题。[标题](scripts/ui/main_menu.gd)调用 `play_bgm("town_bgm")`，对应 `huaiyin_street.ogg`。以下对照仅在临时副本内进行，未进入游戏。

| 标题启动与退出条件 | 退出日志 |
|---|---|
| 原代码播放中退出，分别用 `--quit-after 5` 与 `--quit-after 60 --max-fps 60` | 均报告 4 个 ObjectDB 实例、2 项资源仍在使用 |
| 5 帧，在 AudioManager 的 `_exit_tree()` 停播、解绑播放器并清缓存 | 同上 |
| 5 帧，保留 OGG 加载和播放器绑定，仅不调用 `play()` | 未见该报告 |
| 60 帧，播放后用 `stop.call_deferred()` 提前停播，保留后续帧再退出 | 未见该报告 |

占用链涉及 `AudioStreamPlaybackOggVorbis`、`OggPacketSequencePlayback` 两个播放实例及街景曲的 `AudioStreamOggVorbis`、`OggPacketSequence` 两项资源。证据指向退出时仍在播放，单纯延长标题停留或退树时清缓存均未消除报告。尚不能判定引擎内部释放原因或正常关窗是否受影响。保留现有播放逻辑，未用禁播或延迟退出掩盖报告。若正常退出也复现，再按退出入口与当时曲目核对停播时序。
