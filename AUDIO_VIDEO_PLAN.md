# 音视频制作规范与当前状态（2026-12-28 · R41）

| 类别 | 当前状态 | 后续验收 |
|---|---|---|
| 日常城镇/大地图/战斗 BGM | 未注册正式 BGM；`scripts/autoload/audio_manager.gd` 对缺失曲目保持静音 | 温暖、明快、无哼唱纯器乐原创曲，试听通过后检查循环点与场景切换 |
| 候选音乐 | `audio_reference/town_moon_over_pavilion.mp3` 被评价偏阴森；`town_huaiyin_morning_market.mp3` 含人声，均未接入 | 不重复采用拒收版本，不用原作音乐；悬疑曲也须另行试听决定 |
| 现有音效 | `ui_click.wav`、`combat_hit.wav`、`fanfare.wav` 已由 AudioManager 加载 | 后续原创脚步、门、攻防、技能、胜败等细化；实际听感需单独验收 |
| 开场 | S01–S05 五张正式静帧、镜头平移/字幕及跳过；`video_reference/` S02/S04 MP4 仅候选 | 可选 `.ogv` 转码与真实播放、音视频同步及无视频降级，无需重做合格静帧 |

美术规范见 [ART_PIPELINE.md](ART_PIPELINE.md)，逐项状态见 [资产台账](docs/ASSET_TRACKER.md)；生成或调用收费 API 由制片人授权，夜间验证用 `--audio-driver Dummy` 静音，不改变系统音量。
