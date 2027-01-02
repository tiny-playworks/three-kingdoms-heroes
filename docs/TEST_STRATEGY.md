# 玩法验收与测试入口

2027-01-02 喵总确认：按 Issue 选择本轮新增或直接受影响的定向验证，不再每五轮对账，也不在每个 PR 重复 R59/R60/R61/R62 等已验收整包或全库测试。每周集中一次跨模块回归，必要时可延至半个月；发现实际关联缺陷或用户要求才临时补跑旧项。纯文档 PR 只核引用及范围。保留有独特覆盖的历史测试供周回归；重复、无效、过时且无依赖的测试清理，不能仅因旧编号删除有用基类、用例或放松断言。

## #4 时序战棋

[定向测试入口与覆盖范围](TACTICAL_COMBAT.md#定向复核) 包括棋盘规则、真实视口预判、四类战败、首领抢攻与躲避。两种首领打法和可败事件使用隔离编队或测试定义，不能代替正式剧情验收。

## 安全与通过标准
- 本地 Godot 4.8（Mac `/Applications/Godot.app/Contents/MacOS/Godot`，Windows 对应 console）；用户数据、偏好、日志、截图使用独立 gitignore 测试目录，不能覆盖玩家存档。
- 每个用例以绝对路径设置测试子进程的 HOME、APPDATA、LOCALAPPDATA、USERPROFILE、TEMP/TMP/TMPDIR、XDG_DATA_HOME/XDG_CONFIG_HOME，按驱动规定目录后缀及参数执行。个别旧测试用固定 `res://.godot/*-verify`，检查脚本常量；不要并发复用目录。
- `--headless --import --quit` 做导入；`--headless --audio-driver Dummy -s res://tests/run_unit_tests.gd` 走单测统一启动器（子场景直接启动需独立检查摘要、退出码和脚本错误）。全库启动器用于每周集中回归，不作每个 PR 的固定门槛；旧结果不代表本轮。
- GUI 走真实视口输入，检查目标命中、取消、画面可读性、门槛/返回坐标与朝向、不重复奖励；只有画面截图不是可操作验收。Dummy 不证明声音；headless 不证明视觉；fixture 不冒充长程真实步行。正常退出码 0、零失败、无引擎或脚本错误才算技术通过。实机玩家判断独立记录。

日常入口：本轮 R70 `tests/e2e_r70_travel.tscn`（图形路线、路况、真实鼠标操作与存读档）及 `tests/r70_audio_events.tscn`（音效顺序、声场、设置、迁移）；后续轮次以本轮 Issue 和对应新测试为准。下方历史入口为周回归备选，不要求每次全跑。
## 现行入口（按受影响范围选）
| 范围 | 场景与参数（场景后 `--` 分隔） |
|---|---|
| 云谷新档 [#46](CLOUD_VALLEY_LAYOUT.md) | [图形入口](../tests/e2e_valley.tscn) 使用 `.godot/cv46/verify` 的绝对路径隔离，固定 60 帧。依次独立启动 `--valley --tour`（三院并存档）、`--valley --cold`（接上次室内档、试招）、`--valley --keys`（完整开场和键盘接管）、`--valley --road`（直接出谷、槐荫古渡和回访）。核对每次 `VALLEY PASS` 和同目录对应分辨率 WebP。 |
| 鼠标、场景、行为账 | [R59](../tests/e2e_r59_huaiyin.tscn) `--r59-verify --main/--resume/--negative`；每一参数分别启动、续档用同一隔离根 |
| 古渡/家书 | [R62](../tests/e2e_r62_adventure.tscn) `--r62-verify --bench/--resume/--lift/--home/--solo` |
| 生活与回访 | [R63](../tests/e2e_r63_cargo.tscn) `--r63-verify --start/--air/--air-cold/--ship/--ship-cold` |
| 援护与编队 | [契约](../tests/r64_contract.tscn) `--r64-contract`；[图形](../tests/e2e_r64_aid.tscn) `--r64-verify --aid/--cold/--xuchang-art` |
| 许昌完整街区 | [R65](../tests/e2e_r65_xuchang.tscn) `--r65-verify --reorder/--reorder-cold/--tools-first/--neutral`，见 [实际操作路径](R65_XUCHANG_FIRST_DISTRICT.md) |
| 许昌配给与职业 | [图形回访](../tests/e2e_xuchang_revisit.tscn) `--xc-verify --browse/--guo/--cold/--xun`，使用项目 .godot 下的 xc-verify 隔离根。分别启动，--cold 接 --guo 的手动档。沿用 R65 出谷后定位许昌城门的 fixture，入城后用视口输入。 |
| 槐荫居民 | [R66](../tests/e2e_r66_residents.tscn) `--r66-verify` |
| R68 战斗资源 | [R68](../tests/r68_combat_art.tscn) `--r68-combat-art`，APPDATA目录名 r68-combat-verify，Dummy |
| R68 槐荫职业 | [R68](../tests/e2e_r68_occupation.tscn) `--r68-occupation`，APPDATA 为项目 .godot 下 r68-occupation，图形；额外 `--r68-headless` 仅合同 fixture |
| R68 许昌/柴桑/地图 | [许昌](../tests/r68_xuchang_art.tscn)、[柴桑](../tests/e2e_r68_chaisang_prop_states.tscn)、[地图](../tests/e2e_r68_overworld.tscn)；均为状态契约，隔离环境下运行 |

以上每项详尽环境/阶段指令及旧轮次入口见 [历史测试手册](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/2e7219b1fc7f97d6e73ac3f8dfecb1bb62cef83a/docs/TEST_STRATEGY.md) 和对应驱动源码；不要因旧脚本期望过时而回退新设计。R68 发现旧 R25/R33 脚本解析错误，未声称其通过。最新测试结果及范围 [R68 报告](R68_ART_INTEGRATION.md)，此前报告通过 [FINISHED](../FINISHED.md) 和对应 PR 查阅。

## 玩家验收
交付说明给 2–3 条简洁真实路线，按本 Issue 的功能与失败/回访分支验收，不要求一口气重跑全游戏。玩家低分或反馈具体问题时记录对应 Issue，而非机械更新统计文档。声音、DPI 与 FPS 必须在真实设备上检查，不以软件渲染/静音证据替代。
