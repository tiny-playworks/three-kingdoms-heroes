# 验收方式与历史验证记录

## R65 · 许昌首个完整可玩街区与「炉火不等人」隔离验证

[图形入口](../tests/e2e_r65_xuchang.tscn) · [图形驱动](../tests/run_e2e_r65_xuchang.gd) · [交付与试玩](R65_XUCHANG_FIRST_DISTRICT.md)。每批新建隔离目录 `.godot/r65/<批次>/r65-verify`，仅在子进程将 `APPDATA`、`LOCALAPPDATA`、`HOME`、`USERPROFILE`、`TEMP`、`TMP`（及 Linux `XDG_*`）指向该绝对路径；驱动强校验目录前后缀、`--r65-verify`、Dummy 音频与非 headless 真实图形渲染器，绝不触碰玩家存档。

- 无头导入与单测/契约：隔离目录下跑 `--headless --import --quit`、`--headless --audio-driver Dummy --quit-after 2400 res://tests/unit_suite.tscn`（预期 `438 PASSED, 0 FAILED`，含 29 项 R65 新增断言与 169 条百科精确校验），并在 `.godot/r64/<批次>/r64-verify` 跑 `r64_contract.tscn` 确认 `failures=0`。
- 真实图形 E2E（Linux VM 需以 `xvfb-run -a -s "-screen 0 1280x720x24"` 挂载虚拟显示，走 Mesa OpenGL `llvmpipe` 软件渲染与 `--audio-driver Dummy`）：依次以独立进程运行 `res://tests/e2e_r65_xuchang.tscn -- --r65-verify` 接 `--reorder` → `--reorder-cold`（同隔离根冷重启读手动 1 档）、`--tools-first`（新档先赶农具负账+布告栏申饬+代缴罚金）、`--neutral`（新档未参与中立+旧机制共存），全部要求退出 `0`、stderr `0` 字节、对应 `R65 PASS` 并逐张人工复查 1280×720 WebP。
- 跨轮回归：在 `.godot/r64/<批次>/r64-verify` 复跑 R64 `--xuchang-art`（58 项通过，核查新许昌街区下崔氏家宰与文渊书肆周文独立立姿/头像及百科隔离），在 `.godot/r63/<批次>/r63-verify` 复跑 R63 槐荫 `--start`（217 项通过）。**边界声明**：Linux `xvfb-run` + Mesa `llvmpipe` + Dummy 静音结果不得冒充本机 GPU 帧率、高分 DPI 或实机音频听感，仍须玩家本机亲测。

## R64 · 战斗援护、同名队伍、闲谈与许昌素材隔离验证

[契约入口](../tests/r64_contract.tscn) · [契约脚本](../tests/r64_contract.gd) · [图形入口](../tests/e2e_r64_aid.tscn) · [图形驱动](../tests/run_e2e_r64_aid.gd) · [交付与试玩](R64_COMBAT_PARTY_POLISH.md)。每批新建隔离目录 `.godot/r64/<批次>/r64-verify`，仅在子进程将 `APPDATA`、`LOCALAPPDATA`、`HOME`、`USERPROFILE`、`TEMP`、`TMP` 全部指向该绝对路径；目录外、非 Dummy、非图形或参数不符时驱动拒绝执行，绝不触碰玩家实际存档。

- 无头导入与单测/契约：在隔离目录下依次跑 `--headless --import --quit`、`--headless --audio-driver Dummy --quit-after 2400 res://tests/unit_suite.tscn`、`--headless --audio-driver Dummy --quit-after 1200 res://tests/r64_contract.tscn -- --r64-contract`，要求退出 0、无引擎/脚本错误、`UNIT TESTS SUMMARY: ... 0 FAILED` 与 `R64 CONTRACT END failures=0`。
- 隐藏窗口真实图形：使用 Windows Godot 4.8 console 传 `--audio-driver Dummy --position -6600,0 --resolution 1280x720 --fixed-fps 60 --max-fps 240 --disable-vsync --quit-after 60000 res://tests/e2e_r64_aid.tscn -- --r64-verify --aid`，同隔离根续跑 `--cold`，另跑 `--xuchang-art` 核查崔氏家宰/周文实景、原生 SE/SW 转向、独立头像与寻英志隔离；确认日志 `capped_full_click=true`、`disabled_hover=true` 与人工复查 WebP。
- 跨轮回归：在各自规定隔离根（`.godot/r64/.../r59-verify`、`r60-verify`、`r61-verify` 及 `.godot/r62/.../r62-verify`、`.godot/r63/.../r63-verify`）复跑 R59–R63 选定图形阶段；静音结果不得作实听结论。

## R63 · 槐荫东巷与寻英志

[标题入口](../tests/e2e_r63_cargo.tscn) · [输入驱动](../tests/run_e2e_r63_cargo.gd) · [实测结果](R63_HUAIYIN_LIVING_WORLD.md)。每批建新目录 `.godot/r63/<批次>/r63-verify`，用绝对路径仅在测试进程设 APPDATA、LOCALAPPDATA、HOME、USERPROFILE、TEMP、TMP。目录外、非 Dummy、非图形或阶段参数不符时拒跑。不同进程不要同时占同一缓存和存档目录。

Windows 4.8 console 隐藏运行（Start-Process -WindowStyle Hidden -Wait -PassThru），在项目根目录传 `--audio-driver Dummy --position -6600,0 --resolution 1280x720 --fixed-fps 60 --disable-vsync --max-fps 360 --quit-after 52000 res://tests/e2e_r63_cargo.tscn -- --r63-verify --start`。后续独立进程将末参数依次换为 `--air`、`--air-cold`、`--ship`、`--ship-cold`。两条路线读同一手动档，冷读用各自刚产生的自动档。核对退出 0、对应 R63 PASS、stderr 和引擎日志，不能只看检查数或退出码。全库另在隔离目录用 `--headless --audio-driver Dummy res://tests/unit_suite.tscn`。

## R62 · Windows Godot 4.8 静音图形路线

[入口](../tests/e2e_r62_adventure.tscn) · [输入驱动](../tests/run_e2e_r62_adventure.gd) · [结果和边界](R62_HUAIYIN_PRESENTATION_ADVENTURE.md)。每批新建项目内 `.godot/r62/<批次>/r62-verify`，仅在测试进程将 APPDATA、LOCALAPPDATA、HOME、USERPROFILE、TEMP、TMP 指向该绝对路径。驱动额外核对前三项、目录前后缀、Dummy、渲染器与参数，偏好和存档分组。勿用玩家目录。

- 通过隐藏窗口运行 `--audio-driver Dummy --position -6600,0 --resolution 1280x720 --fixed-fps 30 --max-fps 240 --disable-vsync --quit-after 42000 res://tests/e2e_r62_adventure.tscn -- --r62-verify --bench`。每阶段独立进程，依次用 `--bench` → `--resume`、`--lift` → `--home`、`--solo`。每次须有 R62 PASS 对应阶段标识、退出 0、无脚本或引擎错误。图形输入都走视口。界面取图临时切实际窗口尺寸并校验像素，复位后继续输入。
- R59 portals 的 controls 和 R60 peace/resume 使用固定 60 帧。云谷卷轴出画时先点空地，待镜头停稳且仍是远处宝物光标才继续，无直接传送或假拾取。R59/R61 东侧流程补点实体道具或许褚。兼容性专项只验证既有城门入口及城内往返。
- 全库单测保留错误退出码，退出前等待音频流释放。初始 317/3 和修订依据均见 R62 报告。禁止用 Dummy 输出作听感结论。

## R59 · 槐荫交互、行为账与三条隔离图形 E2E（macOS / Godot 4.8）

入口场景 [tests/e2e_r59_huaiyin.tscn](../tests/e2e_r59_huaiyin.tscn) 与驱动脚本 [tests/run_e2e_r59_huaiyin.gd](../tests/run_e2e_r59_huaiyin.gd)。脚本启动前强校验 `--r59-verify`、隔离环境变量 `APPDATA=.../r59-verify` 以及真实图形渲染器（拒绝无头与非隔离运行），存档与 1280×720 WebP 均写入本地 gitignore 目录 `.godot/r59-verify/`，不触碰玩家存档，不提交截图。

```zsh
VERIFY_ROOT="$PWD/.godot/r59-verify"
mkdir -p "$VERIFY_ROOT"
# 1) 主线、全出入口、隐藏物拾取/取消、地图/名牌/日志/行为账、回访与手动 1 档保存
HOME="$VERIFY_ROOT" APPDATA="$VERIFY_ROOT" LOCALAPPDATA="$VERIFY_ROOT" XDG_DATA_HOME="$VERIFY_ROOT" XDG_CONFIG_HOME="$VERIFY_ROOT" TMPDIR="$VERIFY_ROOT" \
  /Applications/Godot.app/Contents/MacOS/Godot --path "$PWD" --audio-driver Dummy res://tests/e2e_r59_huaiyin.tscn -- --r59-verify --main
# 2) 冷重启读回手动 1 档，核实行为账持久化、淬锋次数与复访防重
HOME="$VERIFY_ROOT" APPDATA="$VERIFY_ROOT" LOCALAPPDATA="$VERIFY_ROOT" XDG_DATA_HOME="$VERIFY_ROOT" XDG_CONFIG_HOME="$VERIFY_ROOT" TMPDIR="$VERIFY_ROOT" \
  /Applications/Godot.app/Contents/MacOS/Godot --path "$PWD" --audio-driver Dummy res://tests/e2e_r59_huaiyin.tscn -- --r59-verify --resume
# 3) 负向与实战分支：独印封窑、惊铃强攻、淬锋+5 目标预览与消耗、托付先走与已失败/行迹账
HOME="$VERIFY_ROOT" APPDATA="$VERIFY_ROOT" LOCALAPPDATA="$VERIFY_ROOT" XDG_DATA_HOME="$VERIFY_ROOT" XDG_CONFIG_HOME="$VERIFY_ROOT" TMPDIR="$VERIFY_ROOT" \
  /Applications/Godot.app/Contents/MacOS/Godot --path "$PWD" --audio-driver Dummy res://tests/e2e_r59_huaiyin.tscn -- --r59-verify --negative
```

- **本轮实测读数（2026-12-31，Apple M4 Pro Metal，Godot 4.8）**：`--main` 退出 0（494 项通过，10 张 WebP）、`--resume` 退出 0（19 项通过，1 张 WebP）、`--negative` 退出 0（288 项通过，3 张 WebP）；另隔离 `--headless --import --quit` 退出 0、`tests/unit_suite.tscn` 中 R59 新增 17/17 通过（全库 232 通过 / 9 项为既有历史旧断言）。
- **未验范围**：静音驱动不代表实机听感，1280×720 不代表 1080p/1440p 高分观感，自动全绿不代表玩家体验验收。详见 [R59 交付报告](R59_HUAIYIN_PLAYABILITY.md)。

## R58 晚间 · 两条样板与初遇专项

在 PowerShell 项目根目录启动独立进程，以下环境变量只改该进程。测试场景拒绝非隔离目录或无图形运行。日志与截图留在 .godot/r58-tales，不提交。

```powershell
$h = Join-Path (Get-Location) '.godot/r58-tales'
New-Item -ItemType Directory -Force -Path $h | Out-Null
$env:APPDATA = $env:LOCALAPPDATA = $env:TEMP = $env:TMP = $h
$godot = 'F:/godot/Godot_v4.8-stable_win64_console.exe'
& $godot --path . --audio-driver Dummy --position "-3200,0" --resolution 1280x720 --fixed-fps 30 --disable-vsync --max-fps 240 --quit-after 20000 --log-file "$h/verify.log" res://tests/e2e_r58_tales.tscn -- --r58-tales --verify *> "$h/verify.out"
```

末尾 --verify 为完整和平线含暂退复谈。替换为 --fight 走战斗与失败，--favor 检查留座，--origins 定向切已有场景查三人见证。另可换为 --pause 在默认和平线西侧中止，下一进程改用 --resume 继续。分开命名日志。看 TALES PASS 对应分支与退出错误，--pause 只看 MIDPOINT。实测范围和阻断记录见[晚间交付](R58_TALES_DELIVERY.md)。历史测试沿用对应时期的输入约定，不据此宣称整库回归。

## R58 清晨 · 隔离续测

在项目根将 APPDATA、LOCALAPPDATA、TEMP、TMP 指向新建的项目内 .godot/r58-dawn，Godot 4.8 使用 `--audio-driver Dummy --resolution 1280x720 --fixed-fps 30 --disable-vsync --max-fps 240 --quit-after 18000 res://tests/e2e_r58_dawn.tscn -- --r58-dawn`。不要带旧版 --r58-isolated。独立 --direct 检查官道直赴古渡与书肆，暗雷绕行可能失败。主线追加 --delivery --save-tags --pause-west，退出后去掉 --pause-west，追加 --resume。仅使用测试档继续和客观读数。5、6 根据自然消耗触发，逐条核对输出，ROUTE PASS 不等于二者均触发。详见 [R58](R58_HUAIYIN.md)。


## R58 隔离图形入口

沿用下方 R57 隔离环境，所有目录名替换为 r58-health，必须预建 .godot/r58-health。运行 [R58 标题场景](../tests/e2e_round58.tscn)，参数为 `--path . --audio-driver Dummy --resolution 1280x720 --fixed-fps 30 --disable-vsync --max-fps 240 --quit-after 16000 res://tests/e2e_round58.tscn -- --r58-isolated`。使用独立配置、slots 和 delivery 两套隔离档。[输入驱动](../tests/run_e2e_round58.gd)继承 R57 的点击、步行和对话工具，所以会有 R57 walk 日志。

附加 `--prefs-only` 改键并退出，下一次 `--check-settings --pause-west` 检查持久化并走西侧清点，`--resume` 从标题续档。复命后的石龛自动档可用 `--resume --forge-only` 查阅并购买。第二条定向路线用 `--delivery` 测分辨率、改键过门、持弓、木签和委托返乡。以阶段标志、实际按键和画面为证，单独的退出码不足以判定。见 [R58](R58_HUAIYIN.md)。

**R57 起的集中验收取代 R42 限制。** 一个可交付体验通常合并 10–30 个实质子项，日常只做必要的定向健康检查。整包才走一次真实入口的隔离静音图形测试，遇阻从游戏实际存档恢复，修正后复查受影响部分。不得改旗标、跳转场景或调整战力充数。检查流程还要审阅 WebP 中的操作反馈、字距、遮挡和空间，列出不足。由玩家亲自验收后决定是否拓展。历史脚本可能仍预期点人自动交谈、到门即进或开战自动弹菜单，不能据此改回旧操作。

R57 入口为 [验收场景](../tests/e2e_round57.tscn) 和 [输入脚本](../tests/run_e2e_round57.gd)。在项目根目录 PowerShell 设置 `$env:APPDATA = "$PWD\.godot\r57-health"`，新建该目录并将进程的 LOCALAPPDATA、TEMP、TMP 同样隔离。使用 Godot 4.8 控制台版参数 `--path . --audio-driver Dummy --resolution 1280x720 --fixed-fps 30 --quit-after 15000 res://tests/e2e_round57.tscn -- --r57-isolated`。槽位在该目录 slots，图像同目录。排障可附加 `--resume` 点击标题继续，需保留上一段的日志和画面。仅对记录中实际走过的入口作结论。

## R41 及以前的历史策略

制片人 2026-12-27 01:34 明确：不是每轮都从开场播放到旧槐荫/许褚战斗全流程。以本轮实际新增和修改的地图、城市、人物、任务、战斗、UI为验收主体。新增内容必须有自己的可操作验证、截图和结果，不能以五次重复旧战斗代替新游戏体验验收。

- 城市/野外内容轮：独立测试档或测试入口直接进入新城、验证进出城/子场景/交互/任务/新遭遇与战后恢复；既有底层未变，不重跑序章、许褚双路线和旧截图。
- 美术轮：真实场景核验新资产的透明、脚点、朝向、碰撞、遮挡、走位、可读性；战斗资产只测试对应新角色/动作或新的战场。
- 系统轮：对 JP、存读档、事件、战斗等改动运行受影响的单元/集成/场景验证，并测试一条有代表性的旧调用路径（若需要），不机械重跑所有旧 E2E。
- 全量回归：仅在底层路由、存档格式、战斗引擎、公共状态改变具有跨模块风险时，或阶段收尾/正式发布前执行一次。已通过的相同版本测试无需无变化重跑。失败则针对问题修复并复测。
- 保留已有自动化测试，测试入口与独立存档隔离，不触碰玩家档；区别自动通过与玩家视觉体验，不以绿灯替代审美验收。

## R26 护粮路线

沿用下方的隔离副本和单测命令。专项执行 `godot --audio-driver Dummy --fixed-fps 60 --quit-after 8500 res://tests/e2e_round26.tscn`。检查退出码 0、`R26 COMPLETE failures=0` 和无报错的合并输出。图形截图写入 `user://tests/r26_<进程号>/`。专项继承 R25 的键鼠事件、等待、断言和截图方法，单独执行本轮路线。

- 从云谷苏醒开始。用场景入口切换地点，定位到交谈范围后发 E、方向键和回车，分别走暗号加密账智取、开灶加强攻。战前存盘并重置后读入，校验守卫、敌人数和战前对白。按棋盘寻路、正常用药和发动技能，胜利后点击回镇按钮。
- 复命后重置并读取自动档，核对两种回访、谢礼不重复、回谷复盘。补测银两不足、暂缓结伴和模拟旧档补邀。未覆盖整段手动步行、所有调查排列或跨进程冷重启。

## R25 复核方法

使用已导入资源的 Godot 4.8 项目副本，在副本中设置独立用户目录。Windows 使用控制台版，合并保留标准输出和错误输出。命令中的 `godot` 指本机对应的可执行文件。

```powershell
godot --headless --audio-driver Dummy -s res://tests/run_unit_tests.gd
godot --audio-driver Dummy --fixed-fps 60 --quit-after 1200 res://tests/e2e_round25.tscn
godot --audio-driver Dummy --fixed-fps 60 --quit-after 3200 res://tests/e2e_round21_battle_ui.tscn
```

- 单测统一从 `run_unit_tests.gd` 运行。启动器不预加载游戏脚本，子进程按正常场景加载 `unit_suite.tscn` 和自动加载节点。仅在子进程退出码为 0、摘要有通过项且零失败、合并输出没有引擎或脚本错误时通过。直接启动子场景会绕过日志判定。负例仅在临时副本注入，分别测试未定义函数和数组越界，后者即使打印全绿摘要也应返回 1。
- v4 模拟档含背包装备、候补武将已穿戴装备与仅取得拓片三种情况。旧版没有独立试炼标记，迁移以拓片记录加专属装备为已领取凭据。缺失装备证据时保留试炼机会。v5 以 `star_trial_1..3` 为准，`collect_star_rubbing_1..3` 只管收集。验证迁移、两种领取顺序与再次载入。
- R25 需退出码为 0、输出 `R25 COMPLETE failures=0` 且无错误。超时退出或脚本报错一律不算通过。图形运行保存 1280×720 WebP 到 `user://tests/r25_<进程号>/`，日志打印绝对路径。加 `--headless` 仅检查逻辑与布局，无截图，并在测试进程中停用音效资源以避免加速退出时残留播放实例。
- 药肆通过视口输入事件操作 E、鼠标翻页与末项、方向键、End、回车购买和 Esc，并核对强制选择不可跳过。许昌书肆复查通用分页。逆序探索使用各地点的交互入口与选项，核对装备、拓片和 JP。
- 博望战实际使用金疮药后模拟全队倒下，点再战、再次失败并点返回。比对战前状态、助阵、位置、朝向、两层返回栈和两个隔离档的原文。另查暗雷冷却和槐荫古渡入口。
- 时序用固定站位、血量与初始时钟，分别比较九曜星落斩连锁火油、百骑劫营 I、奇门缓行、王佐策算 I和致命普攻的八项预估与结算后队列。R21 另跑一次四人实战至胜利，检查三种分辨率和完整胜利标记。R21 会写副本中的旧截图，勿把这些重跑产物覆盖回仓库。

## R30 实机战棋动作

隔离副本运行 Godot 4.8 `--audio-driver Dummy --fixed-fps 60 --quit-after 1400 res://tests/e2e_round30.tscn`。检查退出码 0、无脚本或引擎错误、`R30 COMPLETE failures=0`。WebP 输出到 `user://tests/r30_<进程号>/`。固定野战站位和初始时钟，鼠标点竖向菜单与血条位置，检查重复点击、敌方 AI、命中扣血、受击、许褚推条与菜单交接。其余方向按固定站位调用战斗施招流程，逐拍比对 39 个资源路径、脚点、回位、无镜像、缺帧静立和致命群攻。四正向只查资源缺口。静音运行不评价声音。

## R31 城门与续玩

沿用隔离副本、Dummy 音频和固定 60 帧，执行 `res://tests/e2e_round31.tscn`（上限 1400 帧）。检查退出码、无引擎或脚本错误、`R31 COMPLETE failures=0`。从云谷出口触发自动档。固定槐荫城背出发点、50 步冷却，实走绕墙进城，途中 M/Esc，点酒肆台阶、E 和回车结伴。重设内存状态后点击标题「继续游历」，核对队伍、德行、路线、朝向、两层返回栈和手动档原文。另用模拟已复命状态测试补邀，古渡独行用回车进战和 W/回车撤退。其余六处只查几何可达性。未重跑护粮整战及跨进程冷启动。

## R32 战棋选格、结算和草野实战

使用 R30 的隔离副本和静音图形模式，入口 `res://tests/e2e_round32.tscn`，上限 1400 帧。加 `-- --field-only` 单独跑草野。两项均要求退出码 0、无脚本或引擎错误、分别出现 `R32 COMPLETE failures=0` 和 `R32 FIELD COMPLETE failures=0`。

- 默认专项用古渡尾盘固定站位和剩余一血敌人，实按方向键绕栏，核对[预览](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/142_r32_path.webp)、逐帧轨迹、耗时、撤销、切换目标、Esc 退回和空格击破，点击回镇后重读自动档。七场事件战只在结算处构造首次、同战二次调用和重新进入，比较队伍、银两和物品，另查两场野战独立收益。复用 R25 的五招时序与火油链专项。
- 草野专项预先让许褚入队，从大地图触发指定单刀匪的遇敌提示，回车迎战，之后使用实际站位、技能、行动顺序、AI 和伤害。依次键盘移动主角四格、普攻、受敌反击、许褚移动三格、虎痴裂地，点击战果返回，核对冷却、原坐标和朝向。截图见[出剑](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/143_r32_field_sword.webp)和[重锤](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/144_r32_field_hammer.webp)。未测随机触发频率。

## R33 柴桑三英、跨城赠书与成长

在隔离副本用 Godot 4.8 执行 `--audio-driver Dummy --fixed-fps 60 --quit-after 1400 res://tests/e2e_round33.tscn`。图形版在 `user://tests/r33_<进程号>/` 写测试档及 WebP，无界面版用副本的 `res://.godot/r33_<进程号>/`。验收需退出码 0、无脚本或引擎错误、日志末尾 `R33 COMPLETE failures=0`。本次图形运行有 98 条通过记录，含输入、截图和状态断言。

- 从出谷后的初始数值开始，槐荫进度保持 0。测试将人物放到城门、传送区和交互距离内，再走 E 键、对话选项、实际场景切换、J 纪事、菜单点击及标题「继续游历」。覆盖柴桑 → 南阳 → 许昌书肆 → 柴桑，未测城际全程步行、随机遭遇或战斗。
- [先办鲁肃平粜](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/145_r33_lusu.webp)。未持米船货单就接下委托，再访可直接出资 160 两并答题。鲁肃入队前补交货单，水坞查箱后可保释甘宁。借水道救吕蒙，先交江防图志，南阳取得六韬后存读手动档。[两页纪事](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/146_r33_books.webp)按书区分已读、携带与待寻。许昌答题取得孙子，回柴桑先交六韬再交孙子，验证吕蒙最后入队和急使现身。
- [研习与装配](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/147_r33_growth.webp)检查吕蒙待命再出战、120 JP 习得士别三日、刮目相看首层数值和第三主动槽。[换装](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/148_r33_gear.webp)检查白衣兵法囊的 JP 预览与实收。首次测试发现琴笺未写入自动档，续玩会回到招募时。修复后在标题点击继续，再访急使，核对技能、装备、编成、琴笺、JP 余额和南阳手动档位置。另预置魏三人，只查许昌驿使收信和自动档恢复。
- 未跑鲁肃另两种结案、全部招募顺序、魏蜀完整路线或跨进程冷启动。蜀线当前仅关羽、赵云可归队，诸葛亮后续尚未开放。军师书信只提供线索。

## R34 跨进程续玩专项

隔离副本使用 Godot 4.8，依次执行以下四个阶段。每次等前一进程退出后再启动新进程，四次使用同一个未用过的正整数编号。每组存档位于副本 `res://.godot/r34_<编号>/`。首阶段拒绝复用已有目录。

```powershell
$id = [DateTime]::UtcNow.Ticks
foreach ($phase in 'invite','wei','wu','verify') {
    & $g --headless --audio-driver Dummy --fixed-fps 60 --quit-after 460 res://tests/e2e_round34.tscn -- $id $phase
    if ($LASTEXITCODE -ne 0) { throw $phase }
}
```

在副本根目录运行，`$g` 为 Godot 控制台程序。各阶段还须核对日志末尾出现 `R34 <阶段> failures=0`，且无引擎或脚本错误。实测 4 个进程依次为 30648、13544、33988、30300，32 条检查通过。后三次均通过真实标题页按钮继续。

- 酒肆招募前保存手动一档，E 键选强攻入队。重启后检查许褚唯一、原坐标、东北朝向、两层返回栈及酒肆 NPC 隐藏。
- 许昌官仓直接触发结算，预置其余魏将，向驿使领密札。重启检查西南朝向和领取凭证，复访不重复发放。再预置吴三人和白衣兵法囊，轮换出战，以吕蒙个人 JP 学习并装上士别三日，向急使领琴笺。
- 最后重启确认东南朝向、琴笺标记、密札、出战和待命成员、第三主动槽、饰品及 46 JP。复访急使和重复触发官仓结算均未增加奖励。三次均逐字节核对手动一档，最后读回招募前状态。
- 只测进程重启和持久化，未重跑招募全线、战斗操作或画面验收。未发现需改动游戏代码的问题。

## R35 槐荫井边的借碗旧账

隔离副本下以 Godot 4.8 执行 `--audio-driver Dummy --fixed-fps 60 --quit-after 1100 res://tests/e2e_round35.tscn`。测试档和 WebP 只写副本的 `res://.godot/r35_<进程号>/`。图形验收要求退出码 0、日志无错误或警告、出现 `R35 COMPLETE failures=0`。本次 1280×720 图形运行通过 59 条检查，含操作与五张截图。

- 从槐荫城门按 E 进镇，鼠标点[井沿的碗](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/149_r35_well.webp)，在 J 的「线索与秘技」核对发现前后变化。点药肆石阶绕井进[百工药肆](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/153_r35_shop.webp)，调查[石碾](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/150_r35_mill.webp)，试错、开匣、Esc 暂缓并手动存读。另测先见药碾时的打水提示。实测发现井座挡住药肆入口及回程阿婆的鼠标接近路线，校正井座和接近方向后两处均通过，柜案与掌柜仍可交互。
- 选熬粥后出店，在井边确认恢复气血和内力。经城门去南阳，茶肆问旧事，读回口信检查点。回镇点井，核对[两碗粥](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/151_r35_return.webp)、回气丸一颗、基础 30 JP、自动档恢复位置与复访不重复发奖。槐荫护粮仍为阶段 0。
- 从原手动档另选留药，核对药价和扣款同为 25 两。对比许褚未入队、待命、出战时的[可选方案](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/152_r35_escort.webp)，确认护送将避敌步数补至 12，已有 20 步时不会缩短或叠加。
- 跨城移动、茶肆靠近及部分支路站位用测试定位，许褚用预置入队。只在熬粥分支走完跨城往返，未测全程城际步行、实际随机遇敌率、其他两条结尾或跨进程续玩。未重跑旧战斗。脚本没有衡量新玩家自行发现的概率。

## R37 许昌朱雀街旧灯签

隔离副本下以 Godot 4.8 全程无头静音执行 `--headless --audio-driver Dummy --fixed-fps 60 --quit-after 2400 res://tests/e2e_round37.tscn`（测试档隔离于副本 `res://.godot/r37_<进程号>/`，不启动图形窗口、不触碰玩家存档、不重跑旧套件）。验收要求退出码 0、合并输出零引擎/脚本错误或警告、日志末尾 `R37 COMPLETE failures=0`。本次无头实测通过 97 条检查，`city_xuchang.json` 32 组事件语法校验通过（单框最长 71 字）。

- **探索与推理**：从大地图进许昌朱雀大街，未发现前确认纪事无剧透且东石灯无暖晕；点击东石灯（不误触相邻荀彧）、抽签并在 J「线索与秘技」核对无剧透线索；进城西官仓暗院点击粮袋（不触发假校尉战斗）拆看《急就篇》抄卷；进文渊书肆点击研墨石槽（不误触周文与底簿架），验证两次错答可重选、答对后在无同行名将时仅显 2 项常规方案 + 暂缓、Esc 暂缓并手动 1 档冷重载恢复。
- **四条解法与回访**：
  1. 添油夜读（`bright_lamp`）：校验银两不足 40 两时拒扣；付 40 两后出街见东石灯暖晕并可免费回满全队气血/内力；在主案未结状态向阿婶报喜，确认回气丸 ×1、基础 +35 JP、仁 +4，自动档重载不重复出现报喜项，重返西仓粮袋见回访方胜纸条。
  2. 刮简抵墨（`apprentice`）：读回手动 1 档另选该线，确认周文商店「回气丸」降为 35 两、「避敌烟雾弹」降为 25 两且实扣一致，官印底簿架仍可点击，东石灯切换为工钱竹签。
  3. 荀彧同行（`xunyu_school`）：核对荀彧待命时不介入、编入出战后主动发言并开放官署义塾线；确认兼具东石灯免费回满与书肆回气丸 35 两（烟雾弹仍 35 两），并验证主案已结状态的阿婶报喜与回访对白。
  4. 郭嘉同行（`guojia_ledger`）：核对荀彧/郭嘉同时出战时依次发言并呈 5 项选项、双双待命时不介入、仅郭嘉出战时开放四城活账房线；确认许昌售卖外地商货（如南阳毛尖）每份实涨 +6 两、本地精刻兵书仍守 `sell < buy` 防套利约束，J「跨城行商志」显示活账房提示，并验证灾民已安抚状态的阿婶报喜。
- **任意发现顺序**：另起新档按「先书肆石槽 → 先西仓粮袋 → 东石灯 → 回西仓拆包」验证早线索不剧透且无跨场景读心。
- **未验证边界**：全程无头模式未产出 1280×720 实机画面，未验证东石灯径向暖晕观感、近距悬停提示文字排布、双名将 5 选项在 1280×720 下的按钮视觉间距、音效听感、跨进程冷启动以及真实新玩家无指引发现率。

## R38 柴桑渡的半块船牌

隔离副本下以 Godot 4.8 全程无头静音执行 `--headless --audio-driver Dummy --fixed-fps 60 --quit-after 2400 res://tests/e2e_round38.tscn`（测试档隔离于副本 `res://.godot/r38_<进程号>/`，不启动图形窗口、不触碰玩家存档、不重跑旧套件）。验收要求退出码 0、合并输出零引擎/脚本错误或警告、日志末尾 `R38 COMPLETE failures=0`。本次无头实测通过 94 条检查，`city_chaisang.json` 32 组事件语法校验通过（单框最长 72 字）。同时修复了 `chaisang_dock_pier.gd` 底层 `water_bg` `ColorRect` 默认拦截全屏鼠标点击的问题（补设 `MOUSE_FILTER_IGNORE`）。

- **探索与推理**：从大地图进柴桑江口集市，未发现前确认纪事无剧透；点击平粜义仓粮棚北檐（不误触鲁肃/吕蒙/老船夫/星柱）抽看半块船牌并在 J「线索与秘技」核对无剧透线索；进东栈桥水坞确认未结案前北石栏无暖晕，点击北石栏合拢两半船牌、点击旧粮车底匣打开推理；验证两次错答可重选、答对后在无同行名将时仅显 2 项常规方案 + 暂缓、Esc 暂缓并手动 1 档冷重载恢复。
- **四条解法与回访**：
  1. 雾夜引航灯（`shoal_beacon`）：校验银两不足 40 两拒扣；付 40 两后北石栏亮起暖晕且引航将避敌步数补至 16 步（已有 28 步时不缩短）；在甘宁未结状态向老船夫报喜，确认金疮药 +1、基础 +35 JP、仁 +4，自动档重载不重复出现报喜项，重返粮棚与旧粮车见回访文字。
  2. 修缆互助箱（`rope_coop`）：读回手动 1 档另选该线，确认水坞船行在甘宁案未结与已结状态下均显示金疮药 35 两、烟雾弹 25 两且实扣一致，北石栏无暖晕并显示修缆回访对白。
  3. 甘宁同行（`ganning_bells`）：核对甘宁/鲁肃同队出战依次发言并呈 5 选项、双双待命时不介入、仅甘宁出战开放锦帆铃灯线；确认北石栏亮晕、避敌补至 24 步、金疮药 40 两（烟雾弹仍 35 两），并验证甘宁已结状态的老船夫报喜与回访对白。
  4. 鲁肃同行（`lusu_fund`）：核对仅鲁肃出战开放江渡义修仓线；确认在鲁肃自身「敦厚长者」`+4 两`基础上外地商货（汝南茯苓药材）于柴桑售卖再 `+6 两`，本地银鱼仍守 `sell < buy` 防套利约束，J「跨城行商志」显示义修仓生效，且 `chaisang_lusu_started` 状态的老船夫保留 `联营义约` 在索引 0、`杉木船牌` 在索引 1。
- **任意发现顺序**：另起新档按「先旧粮车底匣 → 先北石栏 → 粮棚北檐 → 回旧粮车开匣」验证早线索不剧透且无跨场景读心。
- **未验证边界**：全程无头模式未产出 1280×720 实机画面，未验证东栈桥北石栏径向暖晕观感、三处近距悬停文字排布、双名将 5 选项在 1280×720 下的按钮视觉间距、音效听感、跨进程冷启动以及真实新玩家无指引发现率。

## R39 宛西驿的半卷左氏

隔离副本下以 Godot 4.8 全程无头静音执行 `--headless --audio-driver Dummy --fixed-fps 60 --quit-after 2600 res://tests/e2e_round39.tscn`（测试档隔离于副本 `res://.godot/r39_<进程号>/`，不启动图形窗口、不触碰玩家存档、不重跑旧套件）。验收要求退出码 0、合并输出零引擎/脚本错误或警告、日志末尾 `R39 COMPLETE failures=0`。本次无头实测通过 90 条检查，`items.json`/`skills.json`/`characters.json`/`city_nanyang.json`（24 组事件，单框最长 68 字）全部校验合法。

- **跨城探索与核信**：进南阳宛城再入宛西古驿，确认未发现前纪事无剧透且 `san_she_counter` 处于锁定；点击古驿案几 `scroll_table`（不误触古驿老掌柜）拾得半卷《左氏》与残符，确认 J「线索与秘技」仅提示赴许昌文渊书肆而不剧透结局；转赴许昌文渊书肆确认 `ny_scroll_ask_zhou` 排在 `leave` 之前（不改动既有选项顺序）。独自核信验证「退避三舍」两次错答可重选、答对得智 +3 并合卷；读回手动 1 档验证关羽/赵云双双待命仍须答题、双双出战依次发言免答、单携赵云出战亦可免答。
- **三结局、独特信物、新秘技与跨城人情**：
  1. 独自托付掌柜（`keeper`）：获【宛西旧驿结】（实装验证血+24、蓝+16、速+6）与 40 JP，未立即解锁秘技；自动档重载验证防重与行囊保留；随后将关羽调入出战回访案几，补悟解锁 `qual_wanxi_zuozhuan`；核对 100 JP 时仅缺 5 JP、补足后耗 105 JP 成功习得并装配「三舍蓄锋斩」（`san_she_counter`）入主动槽 3。
  2. 关羽出战结案（`guanyu`）：获【春秋义节印】（实装验证攻+7、防+6、血+20）并当场解锁「三舍蓄锋斩」；验证古驿老掌柜、宛城解良苦主阿伯、茶肆阿娘及许昌周文四处跨城人情回响。
  3. 赵云出战结案（`zhaoyun`）：获【常山信马符】（实装验证速+10、移+1、防+4）并当场解锁「三舍蓄锋斩」；验证博望流民阿嫂回响。另测关羽/赵云同队出战结案时依次发言、显示 3 结局 + 暂缓共 4 项且 Esc 干净暂缓。
- **未验证边界**：全程无头模式未产出 1280×720 实机画面，未验证案几近距提示文字排布、新增三件饰品与「三舍蓄锋斩」在 J 菜单中的图标/换行视觉观感、新秘技战中施放演出、跨进程冷启动与真实新玩家无指引发现率。

## R40 三舍蓄锋斩实战结算与信物构筑专项

隔离副本下以 Godot 4.8 全程无头静音执行 `--headless --audio-driver Dummy --fixed-fps 60 --quit-after 1400 res://tests/e2e_round40.tscn`（独立档 `res://.godot/r40_<进程号>/`，不启窗口、不重跑旧套件）。验收退出码 0、零错误/警告、`R40 COMPLETE failures=0`，**26 条断言全部通过**，未发现游戏本体实质缺陷（未改动战斗引擎代码）。

- **真实战棋施放（`san_she_counter`）**：主角经正常键盘流程（`技能 → 三舍蓄锋斩 → 方向键选敌 → 空格`）于 2 格命中 `shield_bandit`（排除 3 格 `blade_bandit`），确认实扣 14 MP、无视 8 防破甲伤害精确结算（40 > 未破甲伤害）、自身获得 `+6 防` 护阵并有效减免敌方普攻（连续回合时 `_tick_unit_buffs` 由 2 正常递减至 1）、耗时 98 精确落点于 `TimelineEngine.compute_time_delta`（SPD 120 时 81.67）。
- **三件 R39 信物构筑差异（无障碍同起手格实测，基线 `HP124/MP64/ATK30/DEF19/SPD120/MOVE4/可达30格/伤40/时序81.67`）**：
  - 【春秋义节印】：`ATK37/DEF25/HP144`，秘技伤害升至 **51**（最高攻防爆发）；
  - 【常山信马符】：`SPD130/MOVE5/DEF23`，可达格数扩至 **40 格**、时序耗时降至 **75.38**（最高机动与先手）；
  - 【宛西旧驿结】：`HP148/MP80/SPD126`，最高气血/内力续航、时序耗时 **77.78**。
- **未验证边界**：无头模式未校验战中飘字/护盾标签的 1280×720 视觉表现。

## R41 许昌与南阳之间的自由行走

隔离副本导入资源后，在 Mac Godot 4.8 使用 `--audio-driver Dummy --fixed-fps 60 --quit-after 3300 res://tests/e2e_round41.tscn`。独立档和截图写入副本的 `res://.godot/r41_<进程号>/`。1280×720 图形运行退出码 0，61 项通过（含 6 张截图），无运行时错误或警告，末行 `R41 COMPLETE failures=0`。导入资源另有旧截图目录重复 UID 警告。

| 操作 | 实走距离 | 32 px 步数 | 60 帧游戏时间 |
|---|---:|---:|---:|
| 改前 e7b6f49 逻辑，许昌南门至南阳南门 | 1,259.79 px | 39.37 | 9.02 秒 |
| R41 许昌南门至南阳南门，经塘西北侧 | 1,426.59 px | 44.58 | 10.08 秒 |
| R41 由南阳出城落脚点另经塘南、东岸返回许昌南门 | 1,726.31 px | 53.95 | 11.73 秒 |

- 从标题「继续游历」读取模拟旧档。改前用旧代码无头复测，依次点击 (6155,2760)、(5970,3005)、(5785,3250) 和旧南阳南门。改后去程四次、回程六次视口左键，途中无传送，逐帧检查位移、障碍和相机跟随。两趟分别预置 50、60 步避敌保护，计时不含战斗、读档或城内停留。默认速度 148 px/s。新野预留点到南阳南门为直线 35.89 步，尚无可进城门。
- 另测键盘八向、鼠标转键盘、跨塘绕行、塘岸、江岸和四边界停止不计步、M 定位与 Esc 恢复、两城出入与回访。七处互动脚点检查路径可达。单独复查 R31 槐荫绕墙进酒肆片段和 `verify_city_exteriors.gd`，许昌、南阳、柴桑 `gate_error=0`。
- 去程逐帧回放给遭遇系统，种子 1–64，起始无保护。草野和山林的概率递增起点从 6 步后延至 30 步后，零次／一次／两次遇敌由 2／60／2 变为 14／48／2。另以种子 3 从许昌向东实走 17.81 步遇敌，回车迎战后撤退，确认原坐标、朝向、冷却及继续行走扣步。未重跑完整战斗。
- 旧档覆盖许昌门前、室内返回栈、南阳战前快照和新增水面，另查当前布局存读、方向、冷却及原城址不重复迁移。未读取真实玩家档，未复测跨进程重启。截图与体验差距见 [R41 专项评估](ORIGINAL_FIDELITY_PROGRESS.md#r41-专项评估--大地图探索体验)。
