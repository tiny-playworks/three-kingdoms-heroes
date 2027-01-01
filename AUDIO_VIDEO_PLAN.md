# 音视频制作规范与当前状态

## 当前音视频状态（R68）

沿用三首获批 OGG 与 31 个 CC0 效果。新增运行时生成的单次陶碗接触音（约 105/405 ms），供短叩和放响，待真人试听或用同器实录替换。脚步、翻页与点击仅占前四个声道，另四个留给动作。酒肆及客房使用木地脚步并共用音乐播放实例，跨楼层不插播街景。Dummy 图形验证只记录总线静音、播放对象和触发帧，不代表物理输出。详见 [R62](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/2e7219b1fc7f97d6e73ac3f8dfecb1bb62cef83a/docs/R62_HUAIYIN_PRESENTATION_ADVENTURE.md)。

| 类别 | 当前状态 | 后续验收 |
|---|---|---|
| 日常城镇/大地图/战斗 BGM | 三首原创 OGG 已接入。标题、街巷和山野共用街景曲，醉月酒肆和战斗各用一首 | 样曲获玩家认可，正式游玩时的音量、循环接缝与切场待听验 |
| 候选音乐 | `audio_reference/town_moon_over_pavilion.mp3` 被评价偏阴森；`town_huaiyin_morning_market.mp3` 含人声，均未接入 | 不重复采用拒收版本，不用原作音乐；悬疑曲也须另行试听决定 |
| 现有音效 | [AudioManager](scripts/autoload/audio_manager.gd) 登记 31 条 CC0 音效，含操作、脚步、发力与兵器，旧 fanfare 调用转用 loot | 样本获认可。不同地面脚步、起手与命中同步、武器辨识和混音待实听 |
| 开场 | S01–S05 五张正式静帧、镜头平移/字幕及跳过；`video_reference/` S02/S04 MP4 仅候选 | 可选 `.ogv` 转码与真实播放、音视频同步及无视频降级，无需重做合格静帧 |

美术规范见 [ART_PIPELINE.md](ART_PIPELINE.md)，逐项状态见 [资产台账](docs/ASSET_TRACKER.md)；生成或调用收费 API 由制片人授权，夜间验证用 `--audio-driver Dummy` 静音，不改变系统音量。

历史 R49 标题退出排查及日志见 [冻结记录](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/2e7219b1fc7f97d6e73ac3f8dfecb1bb62cef83a/AUDIO_VIDEO_PLAN.md#r49-标题退出排查)。
