# 三国群侠录：乱纪寻英

浮生实验室的原创汉末历史幻想战棋 RPG（Godot 4.8 + GDScript，纯 2D 固定斜视）。以 2002 年《三国群侠传》的自由漫游、历史名将结缘、智仁勇抉择、技能装配与时序战棋为核心参照，约六七成怀旧体验、三四成原创拓展。不使用原作台词、剧本、美术、音乐或整套数据。

> **R68 [PR #39](https://github.com/tiny-playworks/three-kingdoms-heroes/pull/39) 已合并。** 喵总 2027-01-01 试玩：槐荫 85–90 分，许昌约 60 分。当前聚焦许昌体验；[本轮报告](docs/R68_ART_INTEGRATION.md) · [Issues](https://github.com/tiny-playworks/three-kingdoms-heroes/issues)。

## 当前可玩

- 自定义主角姓名（1–8 字）→ 5 张正式手绘开场静帧（可跳过，S02/S04 视频仍仅候选）→ 云谷观星台苏醒、三隐士赠行囊及可跳过的演武教学 → 步行出谷。
- 四座可回访城镇：槐荫镇（主街、支巷、院落、酒肆、药肆、铁铺、西巷缪家陶院及正屋，可替小满给小客人留座。护粮后可替禾儿送信或陪他亲送，也可去酒肆敲碗报汤、药肆补药、铁铺比较行装）、许昌（朱雀大街、百工甲兵铺及工位、文渊书肆、官仓暗院。可向南门军吏问路、请驿使比价、找程简核册，两案分别结案后可到茶亭叫号装卸）、南阳（宛城、宛西古驿、博望坡道相关事件）、柴桑（江口集市、水坞栈桥）；另有云谷、古渡枯林等可交互地点。十三州总图另有15个未开放历史城池锚点（18个历史命名锚点中三城已开放，原创槐荫镇另计），不等于全图已开放。
- R41 许昌—南阳自由探索样板：地形、入口、碰撞与 M 总图共享坐标。正常去程实走 44.58 逻辑步 / 10.08 秒，回程可选不同走法（53.95 步 / 11.73 秒）；道路不是固定路线，野地有暗雷、自然障碍和战后返位。尚未推广至全部规划地域。
- 八名可招募名将：魏（许褚、郭嘉、荀彧）3/3，蜀（关羽、赵云）2/3，吴（甘宁、鲁肃、吕蒙）3/3。魏、吴已有军师线索，不等于军师入队；目前最多四人出战，六人规模为待评估目标。
- 缪家陶院可替小满争取双印，出柴钱或用留座的人情说服父亲。古渡能调查绳套与船锁，用药酒议和或交战。议和放弃战利品和战斗成长。三位名将的旧影与实际相识地点见[人物对照](docs/narrative/HERO_ORIGINS_R58.md)。
- 古渡护粮战斗结算逐人列出出战或待命、等级、实得 JP、余额及可研习招式示例。回镇后可找周伯复命、回访街坊，错过许褚也可到醉月酒肆补邀。
- 七分区游戏菜单（状态、技能、装备、物品、队伍、任务、系统）与独立八卷寻英志，画面内竖向战棋指令、目标预览、行动时序与可折叠战斗小地图。独立 EXP/JP、技能前置、名将师承、三碑秘技、跨城商贸。
- 近期新增可回访支线：槐荫井边借碗、许昌朱雀街旧灯签、柴桑半块船牌、宛西驿半卷左氏；最后一条提供三种不同构筑饰品与主角秘技「三舍蓄锋斩」。R36 统一文本及剧透规则。
- 独立自动档 + 三手动档，战斗中禁普通手动存盘，战败重试、撤退恢复及旧档迁移。R41 地图布局迁移经过模拟旧档检查，未读取真实玩家档。

## 下一步与真实缺口

- 槐荫样板已认可，细节进入维护。许昌现有街区与案件继续打磨，参考 [#10](https://github.com/tiny-playworks/three-kingdoms-heroes/issues/10)；南阳与柴桑按审议后的短期 Issue 推进。
- 历史人物既有八名可招，魏吴3/3、蜀2/3；未实装的第三将、军师正式同行、三君主救援及终局按 [#25](https://github.com/tiny-playworks/three-kingdoms-heroes/issues/25) 与对应十案推进，不再实施旧新野假讣闻。
- R68 许褚八向原生步行与多组战斗/工位/地貌已接入，仍缺部分兵器方向、角色步态及真实音频验收。详见 [美术缺口](MISSING_ART_SPEC.md)。
- 以 Issue 为短期任务源，PR 为交付证据，不再固定五轮盘账。历史评估见 [玩家反馈](docs/ORIGINAL_FIDELITY_PROGRESS.md)。

## 如何试玩

Windows 双击 [Play.cmd](Play.cmd)，macOS 可运行本机生成的 Play.command（若存在），或用 Godot 4.8 打开 `project.godot` 按 F5。WASD、方向键或左键移动；点击人物/名牌、物件、门标自动接近执行，E 为等价快捷键。右键、Esc 或 Tab 打开人物菜单，J 查任务与行商志，Q 切换追踪，F1 翻寻英志，T 同行闲谈，M 在山野切换总图，槐荫街区、三家店内及缪家陶院切换本地简图。标题和系统页可改键。技能页点星图看本人前置、装配及数字快捷键，装备与物品支持右键。

战斗默认 1 普攻、2／3／9 主动一至三、4–6 用药、7 休息、8 待机。战斗中点金色地格移动，点当前角色或按右键呼出指令。选招后会标出首个可选目标，点目标或用方向键切换、回车确认。自身范围技点本人施放。右键或 Esc 逐层返回，换招保留上次选择。结束演武或撤退需确认。

- 动作及脚点验收台：`res://scenes/dev_anim_audit.tscn`（切换角色、八向、播放和步进）。
- 按 Issue 和实际改动范围集中做隔离图形验收，交由玩家亲自试玩确认，详见[验收方式](docs/TEST_STRATEGY.md)。

## 文档导航

| 关心什么 | 文档 |
|---|---|
| 任务与开发方向 | [Issues](https://github.com/tiny-playworks/three-kingdoms-heroes/issues)、[TODO](TODO.md)、[长期路线](FUTURE.md) |
| 当前交付与历史 | [FINISHED](FINISHED.md)、[PR](https://github.com/tiny-playworks/three-kingdoms-heroes/pulls) |
| 总体设计及实际原版证据 | [GDD](GDD.md)、[原版分析](REFERENCE_ANALYSIS.md)、[原版还原进度](docs/ORIGINAL_FIDELITY_PROGRESS.md) |
| 美术标准、状态、缺口 | [美术流程](ART_PIPELINE.md)、[风格包](art_reference/HAN_25D_TOWN_STYLE.md)、[素材台账](docs/ASSET_TRACKER.md)、[待补清单](MISSING_ART_SPEC.md) |
| 世界及新地点 | [世界舆图与遭遇](docs/narrative/WORLD_ATLAS_AND_ENCOUNTERS.md)、[剧情定案 #25](https://github.com/tiny-playworks/three-kingdoms-heroes/issues/25)、[地图美术规范](docs/narrative/WORLD_MAP_ART_BRIEF.md) |
| 成长、剧情、测试 | [成长经济](docs/PROGRESSION_AND_ECONOMY.md)、[剧情与阵营](docs/narrative/STORY_AND_FACTIONS.md)、[测试策略](docs/TEST_STRATEGY.md) |

## 许可证

本项目自身原创内容采用 [MIT + NO CLAUDE License（MITNC-1.0）](LICENSE)，明确固定在 1.0 版，不自动采用后续版本。该许可证是源码公开（source-available）许可证，非 OSI 认可的开源许可证。第三方依赖、字体及资源如有独立许可，仍以其原有许可为准。

许可证文本来自 [The Shop 冻结的 MITNC-1.0](https://github.com/the-shop/mitnc/blob/main/versions/MITNC-1.0/LICENSE)。
