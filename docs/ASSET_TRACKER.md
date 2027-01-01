# 《三国群侠录：乱纪寻英》逐项美术与音视频素材状态表（Asset Tracker）

## 2027-01-01 · R68 原生动作、独立身份及状态散件（当前候选台账）

R67 main `0155823` 后正式绑定 182/195 初审候选素材单位（163 新 WebP，锤 20 新帧同一新图集）；13 件仅储备不进口。见 [R68 交付报告](R68_ART_INTEGRATION.md)，下方历史欠账仅保留当时状态。

| 实际新增组 | 素材单位 | 当前状态 |
| --- | ---: | --- |
| 主角/许褚/阿木/兰姑 | 74 | 许褚七缺向四步、E/S 攻受；主角剑 E 攻受、锤轴向图集；阿木/兰姑各四帧工位动作。 |
| 许昌居民及职业 | 29 | 程简、阿满、军吏独立现用方向/头像；真实职业帧。 |
| 槐荫其他职业/事件 | 16 | 申叔盘缆、喜子托盘、桑娘按实际红线选择；断桨 prop + 主角三帧匹配拾取；非匹配状态保持旧交互。 |
| 敌兵/郭嘉/荀彧 | 40 | 刀/盾 NE 攻受、铁爪熊 NE/SW 攻受、弓手及荀彧 SW 受击、郭嘉 SW 步态、郭嘉 SE/荀彧 SW 指定策略动作。 |
| 环境 | 23 | 10（六植被+四许昌散件）+6 柴桑现有分支状态道具+7 大地图散件。 |
| 不进口储备 | 13 | 许昌 6、南阳 6、麻绳 1；不在正式 manifest/运行资源中，不算已完成。 |

郭嘉 SE 步态拒收、阎五和禾儿/阿婆过渡不采纳、荀彧步态与其他缺向、古渡患者夹板仍欠。首轮用本机 headless 做帧/状态/锚点验证，R65/R66/R68 实图复验尚未完成，未获玩家验收；不把测试数或文件数等同体验品质。

## 2027-01-01 · R67 共用场景遮挡与接地专项（无美术素材变更）

基于 R66 PR #37 合并基线 `933dfa0`（`feat/occlusion-grounding-r67`），本轮为纯运行时遮挡/接地着色器与场景逻辑专项（新增 `scene_occlusion.gd`、`occlusion_silhouette.gdshader`，升级 `world_occlusion.gdshader`），**未新增、重绘或修改任何图片/动画/音频资产**，R66 全部 11 名居民静姿与头像及无材质契约原样保留。详见 [R67 交付报告](R67_OCCLUSION_GROUNDING.md)；所有既有缺向、行走/劳作帧及许昌剩余 3 名独立居民（程简、阿满、南门军吏）状态保持不变。

## 2027-01-01 · R66 槐荫十一名居民独立身份美术（PR #37 已合并 `933dfa0`）

R65 #36 已合并 a209977；R66 独立补齐槐荫 11 名居民的现用真实单向静姿和各自头像（22 件运行资产，3 张非运行源图）。原 actor ID、任务、地图、位置、发现机制与既有专属角色均不改变；取消 11 名染色借脸，发言者、百科同一身份。导入通过、Mac 隔离单测 503/0、真实鼠标场景 200 项与 22 张截图。每人另七向、走路与劳作帧依旧待补，禁止镜像；许昌程简、阿满、南门军吏仍另批。技术通过不替代双审和玩家评估；历史估值及 R69 例行审查不变。详见 docs/R66_HUAIYIN_RESIDENT_ART.md。


## R65 · 豆导审查补图（PR #36 同轮，已接入，待玩家验收）

- Gemini 原图 2048×1152，分别转 WebP 为 `scenes/xuchang_forge_interior.webp`、`scenes/xuchang_bookshop_interior.webp`，两处按实际门槛、地面、家具、碰撞、前景遮挡、地图地标与隐藏底簿命中重新校准；不再复用槐荫铁铺/药肆背景。第三张斜路仅保留 `art_reference/r65_xuchang_avenue_material.webp` 供纹理参考，未拉伸覆盖官街路径着色器。
- GPT 独立原生 SE/SW 立姿与头像，共 6 件：`xuchang_smith_xing`（老邢）、`xuchang_charcoal_hauler`（赵三）；160×232，脚点 y226，头像 200×200。无染色借脸、无镜像、无走帧；其余各 6 向和走帧仍缺。
- GPT 7 件透明散件：满/空炭筐、炭箱、独立空炭车、炉火排期牌、军械半成品架、农具架。满/空与车上炭箱根据既有结局换态，动态色签留程序叠绘；两架与案几是可排序、带碰撞的独立对象。复用已合格建筑及粮车用于真实赈粮事件，不重复绘制。
- 原初 Antigravity 候选下列“5 名借脸、室内/炭车/排期牌复用”属于初交历史；当前仍欠程简、阿满、南门军吏独立身份图，炭质细分与独立申饬纸张、其他方向和真实动作、玩家视觉及音频验收。

## R65 · 许昌首个街区复用与明确缺口（未新增欺骗性复用图，待玩家验收与后续补绘）

- **已复用合格资产（近景比例校准）**：
  - 既有许昌建筑 `xuchang_yamen`（1.44）、`xuchang_bookshop`（1.36）、`xuchang_tea`（1.28）、`xuchang_weapons`（1.38）与外围坊墙建筑、石灯、石栏、布告栏、书简案、水井、粮车/粮袋，按 2:1 斜视官街坐标重建碰撞、脚点与前景淡化。
  - 新增许昌专属青灰汉砖官道着色器（`scripts/world/xuchang_ground.gdshader`），复用 `gravel.webp`、`loess_dirt.webp`、`grass_dirt.webp` 纹理源；保留 R64 周文与崔氏家宰 6 件独立 SE/SW 静立与头像。
  - 百工甲兵铺室内（`xuchang_forge_interior`）暂复用已审 `huaiyin_forge_interior.webp` 切面几何叠加冷灰青官坊灯光着色器；门前排期牌复用 `courier_signpost.webp` 叠加可动态变色的斜向甲/乙木签；炭车复用调暗 `grain_cart.webp` 与 `grain_sacks.webp`。
- **明确记录的新增缺口（未冒充专属新图）**：
  - 5 名许昌新居民——炉头·老邢（暂借 `sandbar_oarsman` 染色）、书吏·程简（暂借 `merchant_chen` 染色，尚带药箱轮廓）、屯田户·阿满（暂借 `liu_erniang` 染色）、炭脚·赵三（暂借 `courier_ashun` 染色）、南门军吏（暂借 `hedong_spearman` 染色）——全部使用独立 `person.<id>` 隔离百科与行为账，均缺独立三头身立姿与 200×200 头像（严禁镜像伪造八向）。
  - 另缺许昌百工甲兵铺专属室内底图、黑漆官坊排期牌独立道具及山炭筐车独立道具，详见 [MISSING_ART_SPEC.md](../MISSING_ART_SPEC.md) 与 [R65 交付报告](R65_XUCHANG_FIRST_DISTRICT.md)。

## R64 · 许昌周文与崔氏家宰静态人物储备接入（已接入并抽查实图，待玩家验收）

- 来源 `.godot/r63/director-art/` 导演 6 件独立透明 WebP 候选（原 PNG 保留在忽略目录未入库），经逐张目视核对三头身比例、人物辨识度（周文褐帽青衫持书简；崔氏家宰深靛布衣持田契，非拒收盔甲稿）、真实 SE/SW 非镜像重绘与干净透明通道后正式入库：
  - `assets/art_han25d/chars/bookseller_zhou/idle_{SW,SE}.webp`（160×232，脚点 `SW (74,226)` / `SE (83,226)`）与 `assets/art_han25d/portraits/bookseller_zhou.webp`（200×200）
  - `assets/art_han25d/chars/cui_steward/idle_{SW,SE}.webp`（160×232，脚点 `SW (72,226)` / `SE (83,226)`）与 `assets/art_han25d/portraits/cui_steward.webp`（200×200）
- `assets/art_han25d/manifest.json` 诚实登记 `native_idle_directions: ["SE","SW"]`、`missing_idle_directions` 6 向、`missing_walk_directions: ["all"]`、`walk: {}`，无镜像（`flip_h=false`）。移除 `directional_sprite_2d.gd` 中两条 `merchant_chen` 别名，精准替换 `xuchang_bookshop_interior.gd`、`xuchang_main_street.gd`（含 L636 识契分支）与两城 21 条周文对白头像；槐荫 `merchant_chen`（7 条对白及百工药肆）与南阳古驿老掌柜（2 条）未改动。
- 已于 Windows Godot 4.8 隔离图形批次 `.godot/r64/run4/` 实拍并人工核查 `xuchang-art_cui_street.webp`、`xuchang-art_cui_talk.webp`、`xuchang-art_zhou_shop.webp`、`xuchang-art_zhou_talk.webp`、`zhouwen-only_01_codex_zhouwen_only.webp` 与 `zhouwen-reload_01_huaiyin_shop_interior.webp`。仅限静态储备接入，不代表许昌全城玩法验收或八向动画完整。

## R63 · 东巷与酒肆外，已接入，待玩家验收

- 东巷保留 `props/dock_cargo.webp` 225×230，源图脚点 (112,226)。同一物件上区分箱面、桩脚绳盘，原图坐标叠绘紧绳、垫片、活扣和十字绳，跟随箱体排序。线条为可替换表现，箱盖未逐帧打开。阿榆 SW、庄七 NE 沿用专属定姿，申叔仍借周伯形象。
- 东坡保留原紫苏采前后图，移开压在巷口的外围住宅与遮住庄七的树，墙体、脚影、碰撞随物件一起移动。酒肆出门处粮棚复用 `world_occlusion.gdshader` 让出主角轮廓。截图仅在本机，见[R63](R63_HUAIYIN_LIVING_WORLD.md)。
- 未增加或覆盖图片、音乐、候选素材。三首批准 BGM 不变。手部和职业道具缺口见[缺件单](../MISSING_ART_SPEC.md)。

## R62 · 古渡与槐荫，已接入并抽查本地 WebP，待喵总验收

- 新作透明源图 `assets/art_han25d/props/zhou_supper_board.svg`（184×130）承托原五碗分区图。与碗共用排序，脚影、碰撞和点击归案。三处 `herb_spot_{well,south,east}.svg` 及各自 `_cut.svg` 共六图，半尺寸显示，露土留茬，沿用 R61 采集状态。均为可替换候选，保留导入描述。
- 复用 `huaiyin_hd/letter_event` 禾儿 SW、阿婆 NE 各三张 240×232（脚点 120,226），按句切换。古渡沿用 seat、support、rein、buckle、lift、chock，校准车板、托辕、缰绳和楔木的相对位置。许褚 SW 行走四张 224×280（112,265）仅核实既有资源。其余方向不补镜像。
- 复看 R57 芦苇、树冠、棚顶、客房楼梯、缪家碗组和满架候选。芦苇不能区分三处药材，整架固定碗会覆盖翻碗，其他图未解决当前接触问题，留在参考区。未替换合格地表、建筑、在用帧或原声。
- 本地证据与遗留分列于 [R62](R62_HUAIYIN_PRESENTATION_ADVENTURE.md) 和[缺图表](../MISSING_ART_SPEC.md)。

## R58 晚间 · 已接入，待玩家视觉验收

- assets/art_han25d/cursors/jade_*.svg 共七张原创透明矢量及 Godot 导入记录。黑褐轮廓、暖白手指、青玉袖口、朱色禁标。160 像素源图按 40 逻辑像素渲染。移动、门和禁用以箭尖 (2,2) 接触，交谈用指尖 (4,4)，远处发现用星芒 (9,9)，拈取或拖拽用手指 (9,9)，察看用镜心 (15,15)。旧 PNG 只留对比。沿用项目实况记录，[同期攻略](https://gl.ali213.net/html/2002/4328.html)与[《博德之门》手册](https://dosdays.co.uk/media/games/baldur/BG_Manual.pdf#page=9)用于辨认动作语义。原版指针尺寸和热点未核，无原版贴图。
- .godot/r58-tales/verify_pointers.webp 在槐荫镇实景叠排，上旧下新。七个热点取样非透明，verify_bamboo_far、near、spent 和 verify_book6 分别看实物与菜单。未覆盖系统缩放、高分屏、玩家视距。
- assets/art_han25d/props/ford_snare.svg 原创铜铃与绳，接入古渡车辙。塞铃后侧倒，响铃收走。已有实景静态证据，缺动作帧。旧影复用现有肖像，未补城镇背景。木楔仍见人手悬空，周文独立美术与既有武器缺向未补。

## R58 清晨增量 · 2026-12-30

原生 Codex ImageGen 编辑，19 张透明候选源及[提示词](../art_reference/r58_dawn/PROMPTS.md)，离线切片见 tools/import_r58_dawn.gd。按格筛选、固定鞋底、保留透明，未程序镜像。运行时使用 assets/art_han25d/manifest.json 的 weapon_atlases 及 ford_* 道具，源图不入游戏。未调用外部收费 API。

| 已接入 | 本机核对与仍缺内容 |
| --- | --- |
| 主角弓 64 格，八向静立 8、步幅 21、射击 23、受击 12 | 八向每向 2–3 张走帧，四斜向与东西射击，东北无独立收势，正南北射击及轴向受击借最近同兵器方向。弓身、背带和手部仍有细跳。战中抓到四拍射击和三拍受击。 |
| 长枪、环刀各 36 格，方锤 12 格 | 枪刀八向站立、两步、四斜向三拍攻击，缺受击和正向攻击。锤仅四斜向站立及两步，轴向借最近站姿，缺攻击受击。检视过图组和换装，未逐向实战验收。 |
| 复用粮车，新增坐车、扶护、扣套、执缰、抬辕、木楔 6 个透明件 | 夹板和抬辕线运行可见。座位、手与车辕、缰绳接触仍需打磨，人物无连续搬运动画。木楔分支未实走。周文仍借陈货郎行走形象及对话肖像，尚缺专属图。 |

本机复看以 .godot/r58-dawn 的联系图、战斗和发车前后 WebP 为准。以上均待玩家验收。


## R58 · 2026-12-30

原生 Codex ImageGen 默认模式只生成一张透明四格兵器图。[原始 PNG](../art_reference/r58_forge_atlas.png) 留作参考，[运行 WebP](../assets/art_han25d/props/forge_atlas.webp) 640×640 随 import 入库。逐格检查刀、枪、弓、锤，HanIconBadge 已接装备、星图和寻英志。桑木弓在实机物品页与技能页复核，其余三件待逐件实机验收。主角换兵器的行走、攻击姿态缺图。街与院复用原黄土、草泥与碎石纹理。R57 两批不重复生成或导入。

<details><summary>生成提示原文</summary>

Single square transparent game inventory sprite atlas for an original hand-painted late Han Chinese tactical RPG. Exactly 2 columns x 2 rows aligned to four equal square quadrants, 12% clear padding inside each tile. Four distinct whole weapons from the same humble forge, floating individually, each tilts bottom left to upper right. Top left a straight single-edged steel Chinese ring-pommel dao saber with russet wrapped grip. Top right an ashwood spear with a leaf-shaped steel point and small dark red horsehair tassel at the socket. Bottom left a stringed recurved mulberry bow, complete thin taut bowstring, no arrows. Bottom right one stout iron war hammer with a squared head, wooden haft, leather grip. Nostalgic 2D illustrated game sprites, three-quarter view, restrained gouache shading, clean dark umber ink outlines, warm bronze fittings, matte iron, warm light from upper left. Strong silhouettes legible at 64px. No text, decorative borders, frames, ground, cast shadow, glow, grid lines, aura, people or other objects. Transparent alpha throughout the empty areas, clean square atlas.

</details>

## R57 同批第二轮素材接入（2026-12-29，非新 R）
- 刀手、盾兵各实际接入 SW 攻击 3 帧、受击 3 帧（12 帧）；manifest 明确脚底锚点，沿用真实伤害/攻击/受击时序，局部动作完成后返回 idle；NE 和其余方向不得冒充，行走等仍缺。
- 赵翁 SE 写字及小满 SW 陶作各 4 帧固定工位循环（8 帧）已绑定；不作移动动画，桌案按实景遮挡；赵翁桌案缩至 0.38 并同步校准碰撞，坐位调至桌后左侧，独立图形复查可见头、上身、双手及执笔动作。苗家修坯矮案已换成新图并校准底座锚点，古渡四名坐姿待救车夫补轻浅接地软影。
- 装满碗的固定晾架候选会覆盖空/翻碗动态状态，独立碗组与既有餐桌两副碗筷重复，均不强行绑定；原有动态晾架保留，后续需要真正独立透明的空架与可翻碗配件。
- Godot 4.8 独立新档图形定点实测：赵翁/小满工作帧加载与循环、刀手/盾兵 SW 攻击→实际扣血→idle、受击→实际扣血→idle、NE 不伪造，全 17 项通过，退出码 0；退出时仍有既有 ObjectDB/资源占用警告。本轮不替代玩家体验验收，不提升基线评分，未动用户存档。


## 2026-12-29 · R57 Gemini 二次审图后的接入
实际采用 13 件 WebP：assets/art_han25d/huaiyin_hd/r57_gemini/ 内阿婆、陆九、四车夫双态、古渡探索底图、醉月客房底图与独立前帘。原候选目录只保留高分参考和 4 件未采用候选；未复制重复运行时图。四车夫、阿婆和陆九按 manifest 的实图鞋底/坐姿支撑点落位；无镜像、无假走路。古渡重新校对真实路径与水面/坡地阻挡，不替换战棋美术；新客房真实进入/返回。短木梯与门槛透视不贴合，芦苇、草棚顶、树冠重复于新底图或未找到自然落点，仅保留 art_reference/gemini_r57_candidates 供未来复用，不标为实装。图形专项 0 失败，详细验收仍待喵总。

> **当前状态速查（R41，2026-12-28）**：九位主角/名将八向静立、主角八向步态；许褚及其他七名队友完整步行仍缺。R30 39 张攻击/受击已接入部分方向；R28 云谷正式底图已接入；四城外观、五张静帧已实装；R41 地形样板已验收，音视频仍候选。当前缺口以 [MISSING_ART_SPEC.md](../MISSING_ART_SPEC.md) 为准。下文按时间留历史候选与验收，不应从早期待制作条目重复生成已完成素材。

### R30 战棋实机复查（2026-12-28）

39 帧已按 manifest 脚点接入。主角、许褚 SE/SW/NE 各有攻击和受击三帧，许褚另有 NW 攻击三帧。主角 NW、许褚 NW 受击和双方四正向保留本向静立及短位移反馈，无镜像。伤害技共用武器动作，专属施法、战吼、许褚步行仍缺。

Godot 4.8、1280×720、战棋比例 0.42。对照[出剑](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/136_r30_sword.webp)、[受击](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/137_r30_recoil.webp)、[重锤](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/138_r30_hammer.webp)和[原尺寸连续帧](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/139_r30_beats.webp)。对照图每人四行 SE/SW/NE/NW，每行待机、出招三拍、受击三拍。脚底和武器边界可辨，主角脸型较待机成熟，许褚跨步时腿略长，NE 锤落点偏低。保留为当前可玩版本，旧静立换肩与动作比例仍待美术复核。

### R30 主角与许褚战棋动作候选（接入前记录）

此批 Gemini Banana 3 原图，供 Codex 做切图与站姿对比、动作时序及实机验收；未接入运行时，禁止标记为正式动作。统一绿底，禁止镜像补方向。

- `art_reference/r30_lin_sw_combat_candidate.webp`：林青云 SW 3列×2行；上排左至右为右手拔剑蓄势、平斩、回势；下排后仰受击、踉跄、站稳。初筛服装、发带、剑鞘及右手持剑一致，动作有明确变化（两张恢复姿势很接近属正常）；脸比原站姿稍成熟，入库前须在正常战斗比例下与原 idle_SW 并排验收。中间格剑尖靠近相邻格，需按连通区域准确抠图、不裁断剑；确认不合格的帧保持候选。

- `art_reference/r30_xuchu_sw_combat_candidate.webp`：许褚 SW 战棋六帧候选（3×2）。上排蓄锤/下砸/回肩，下排后仰/踉跄/站稳。对照 idle_SW：铁札甲、朱红内袍、黑髻浓眉短须、双头方形重锤与原肩方向基本一致；面部较成熟，腿身比例略长，锤柄握法及脚点需在实际战棋尺寸核验。原图绿底，无跨格；未正式接入动画。

- `art_reference/r30_lin_ne_combat_candidate.webp`：主角 NE 背斜六帧候选，3×2 上排拔剑/右上挥剑/回势，下排后仰/踉跄/站稳。真正背向，右手剑及左侧鞘、两条青发带和青袍保持一致，脚步有区别。对照 idle_NE，身形偏战斗马步、袍摆略短；测试实际战棋尺寸、足底锚点和挥剑第2帧边界。未实装。

- `art_reference/r30_xuchu_ne_combat_candidate.webp`：许褚 NE 背斜六帧候选，3×2 上排蓄锤/挥砸/回肩，下排后仰/踉跄/稳住。与 idle_NE 背面铁甲红袍、锤头左肩一致；第2帧挥锤方向偏屏幕右侧、第4/5帧后仰和退脚明确；回肩握柄横向与静态背锤略异，需与SW校准实际尺寸与足点。未实装。

- 00:20 许褚 SW 1×4 行走重试：虽头身比例与背锤比上一轮一致，但屏幕前伸脚的第1/3帧仍无可靠左右交替，第2/4近似重复，暂不下载、不接入真实步行。先专注可验证的战斗动作；战棋初始化盟军SE、实际朝向为8向，继续补SE/NW独立方向。

- `art_reference/r30_lin_se_combat_candidate.webp`：主角 SE 正斜六帧候选，3×2 上排拔剑/右下平斩/收势，下排后仰/退步/站稳。青袍、发带与持剑手基本一致，挥剑帧身体自然转动；第四至六帧更偏正面，剑鞘在部分帧被遮或随转身位置变化；脸稍成熟，需与 idle_SE 在正常战棋尺寸比对。未实装。

- `art_reference/r30_xuchu_se_combat_candidate.webp`：许褚 SE 正斜六帧候选，3×2 上排蓄锤/右下挥砸/回肩，下排后仰/退步/站稳。双头锤在画面左侧，符合 idle_SE；铁甲红袍黑髻和此前动作相符，第4帧抬头、第5帧腿后退明显。面朝方向较正，需在实际画面校准大小/锚点。未实装。

- 00:38 林青云 NW 战斗图连续两次拒收：初稿第1格身体朝前且挥剑/收势变左手；重做虽全背向但第2/3/6格仍为左手剑、第4/5格变回右手且第1格多剑鞘，无法组成一致动作。不下载不接入。保留 NW 静态方向与诚实降级，待后续正确素材。

- `art_reference/r30_xuchu_nw_combat_candidate.webp`：许褚 NW 背向候选。仅允许上排3帧攻击（蓄锤/左侧挥砸/回肩）进入资源处理，锤头在画面右肩与 idle_NW 一致；底下第4/5格变为NE、锤换肩，**整行受击拒收**，不将其伪装为NW。主角NW整组拒收。至此Banana3生图停止，共7张候选图（其中一张部分有效），资源层最多39个有效帧，须继续切图检验。

**R30 资源预处理完成（2026-12-28）**：`tools/import_r30_combat.gd` 已按透明分隔切图、去绿底、同一原图统一比例，并以原静态人物体高及脚底锚点归一，导出 39 张透明 WebP，`green_px=0`。主角 SW/NE/SE 各攻击3帧+受击3帧（18张）；许褚 SW/NE/SE 各6帧，NW仅攻击3帧（21张）。资源路径/尺寸/锚点写入 `assets/art_han25d/manifest.json` 中各角色 `attack`、`hit` 字段。切图对比见 `docs/screenshots/135_r30_combat_cutout_audit.webp`，左列是旧待机，后六列分别为攻击和受击。人物体型与原待机略有差异，仍需实机确认。**仅资源层完成，尚未接入动作播放；不要宣称八方向完整，不要镜像或用反向图假装缺失方向。** 缺失方向保留原待机/明确的临时反馈；许褚步行动画仍缺。Codex 下一步接入战斗攻击、命中时序及位置锚点，重点检查触发与恢复、朝向、武器、视觉连续性，再做独立体验审查。

### R29 区域敌兵独立造型正式接入与视觉验收（2026-12-27）

三张 2720×1530、3 列×2 行绿底候选原图（共 9 角色、18 个 SW/NE 静态姿势）已通过 `tools/import_r29_enemies.gd` 动态透明分列切图、绿幕抠色去绿边（全 18 帧 `green_px=0`）、按躯干净身高归一化（保留长戟/长矛/钩镰自然高度不缩矮角色）与足底中轴锚点校准，并从 SW 正面裁出 9 枚独立人物头像。全部 9 角色均满足前后同身份、右手持械/左手鞘筒同侧、严禁 `flip_h` 镜像（双底色+头像联系表见 `docs/screenshots/131_r29_enemy_cutout_audit.webp`）；已在 `manifest.json`、`data/characters.json`、`directional_sprite_2d.gd`（移除 9 项旧 alias 复用）及 3 处战前 NPC 正式实装，**数值、技能、剧情均未改动**。

| 原图 | 三个角色（独立 ID · 从左至右） | 状态 | 实机战棋验收 |
|---|---|---|---|
| `art_reference/r29_xuchang_masked_enemies_candidate.webp` | `granary_captain`（官仓假校尉）/ `masked_halberdier`（暗脉长戟手）/ `masked_crossbowman`（暗脉连弩手） | **已接入实机 · 视觉验收 ✅** | `132_r29_battle_xuchang_granary.webp`（石院战棋 + 独立头像） |
| `art_reference/r29_nanyang_constables_candidate.webp` | `hedong_pursuer_cap`（河东追捕校尉）/ `hedong_spearman`（**河东长矛步卒**）/ `hedong_scout`（解良缉捕游哨） | **已接入实机 · 视觉验收 ✅**（`hedong_spearman` 原名“河东长枪骑卒”但候选无马且移动 3 格，已诚实对齐显示名为“河东长矛步卒”，不冒称骑兵，数值不变） | `133_r29_battle_nanyang_pursuit.webp`（宛西古驿破围战 + 独立头像） |
| `art_reference/r29_chaisang_impostors_candidate.webp` | `smuggler_captain`（伪商水贼督战）/ `hook_sailor`（钩镰水手）/ `oil_thrower`（火油掷手） | **已接入实机 · 视觉验收 ✅** | `134_r29_battle_chaisang_dock.webp`（柴桑水坞火油战 + 独立头像） |

备注：此批包含 9 角色独立 SW/NE 战棋待机与 9 枚独立头像；走路、攻击与受击动画仍按计划留作后续欠账，不伪装完成。


### R28 Gemini 静态素材正式接入与视觉验收（2026-12-27）

四张 Gemini 候选原图均已通过 `tools/import_r28_assets.gd` 完成等比压缩 / 洋红深度抠色与去粉边（全部 `pink_px=0`，双底色联系表见 `docs/screenshots/123_r28_cutout_audit.webp`）、锚点与碰撞校准并**全部正式接入实机、逐场景视觉验收通过**（四景前后对比见 `docs/screenshots/130_r28_before_after_compare.webp`）：

- **云谷正式空石坛**：`art_reference/r28_cloud_valley_ground_candidate.webp` → `assets/art_han25d/scenes/cloud_valley_ground.webp`（1600×900 等比 16:9，无拉伸，有损 WebP 0.90 压缩至 333KB）。**已接入实机 · 视觉验收 ✅**（`124_r28_cloud_valley.webp`）。已将残浑仪正中落于中央圆石坛座、演武木桩归位西北浅土区、石案与石灯对齐石坛、三隐士环坛落位；移除与新石阶/石墙重复的旧叠层散件，新增 `walkable_polygons` 精确锁住菱形石坛内缘与东南石阶走廊（禁止踩出悬崖），并同步修正教学战棋底图居中偏移。
- **柴桑平粜义仓三件套（乌篷米船 / 开敞粮棚 / 商契木牌）**：`art_reference/r28_chaisang_grain_trade_candidate.webp` → `assets/art_han25d/props/{chaisang_rice_boat, chaisang_grain_shed, chaisang_trade_sign}.webp`（420×289 / 420×389 / 159×220，33.9KB / 53.7KB / 14.6KB，全部 `pink_px=0`）。**已接入实机 · 视觉验收 ✅**（`125_r28_chaisang_market.webp`、`126_r28_chaisang_pier_boat.webp`）。集市以平粜粮棚替换原粮车占位、以商契木牌替换水坞告示木桩；复审修正初版船体搁浅问题，扩展柴桑集市与水坞栈桥南/东侧无缝羽化江面视野（`extra_camera_margin`）并补柔和江水倒影波纹，使乌篷米船在两场景正常镜头下均完全浮于水面、近岸自然停靠。
- **南阳宛西古驿独立驿站建筑**：`art_reference/r28_nanyang_post_candidate.webp` → `assets/art_han25d/buildings/nanyang_west_post_station.webp`（700×501，98.3KB，`pink_px=0`）。**已接入实机 · 视觉验收 ✅**（`127_r28_nanyang_west_post.webp`）。保留拴马棚下底座地表并净除粉边，按 `0.76` 比例与独立 2:1 菱形碰撞实装于宛西古驿右上院落，调整老掌柜至石阶前、错开石案/天璇残碑/河东校尉避免遮挡，保留 `(455, 560)` 战后返位与原有剧情/战斗逻辑。
- **许昌城西官仓暮色石院**：`art_reference/r28_xuchang_granary_ground_candidate.webp` → `assets/art_han25d/scenes/xuchang_granary_battle_ground.webp`（1280×720，260KB）与 `xuchang_granary_yard_ground.webp`（1600×900，382KB），均严格 16:9 无拉伸、无烘焙格线。**已接入实机 · 视觉验收 ✅**（`128_r28_xuchang_granary_yard.webp`、`129_r28_xuchang_granary_battle.webp`）。官仓暗院与 `xuchang_granary` 战棋同步换装石院底图，运行时 8×6 棋盘与砖石斜向贴合、无双层格线且角色/障碍清晰可读；原有 `granary_battle_ground.webp` 留供南阳古驿及野外土路战场使用。
### R26 槐荫护粮记

沿用现有粮车、城镇、古渡与人物头像。截图 113–118 已检查。横车救人通过对白和战斗状态表现，未制作救援动画。

**R27 已接入实机并视觉检视（2026-12-27）**：Codex 生图原始参考归档为 `art_reference/r27_huaiyin_tableware_sheet.webp`（1536×1024）。周伯五只粗陶碗采用 `zhou_empty.webp` / `zhou_millet.webp`（480×80，同锚点，5×96×80）；开灶或凯旋切换盛粥状态。许褚酒肆采用 `xuchu_bowl.webp`（100×78）和 `xuchu_sticks.webp`（133×78），贴合桌面斜视角。四项均为透明 WebP，实机图 119–122 已检视，隔离渲染覆盖空碗、盛粥、开灶、酒肆和交谈，已有脚本/资源哈希与最终测试副本一致。只验证本批素材，未跑全部旧剧情。R27 当时云谷空石坛仍缺，R28 已正式接入；横车救人动画仍待制作。

> **状态口径（严格区分四态）**：
> - **已有参考**：已落盘至 `art_reference/` 或 `video_reference/`，尚未切图/处理或仅作构图参考。
> - **待制作**：尚未产出，当前在实机中明确使用**可替换过渡图**或**明确标注的程序占位**。
> - **已接入实机**：已切分/抠图/规范脚点并落盘 `assets/art_han25d/`，在 Godot 4.8 场景中真实渲染。
> - **视觉验收**：已通过实机或 audit 联系表截图（WebP）人工检视边缘、比例、朝向与无色溢。

---

## 一、核心角色精灵（8方向 / 关键NPC）

| 批次 | 资源项 | 规格与来源 | 已有参考 | 已接入实机 | 视觉验收 | 备注 / 已知缺口 |
|---|---|---|---|---|---|---|
| 基础 | 主角（林青云）8方向静立 | `art_reference/lin_qingyun_idle_eight_directions.webp` (2×4, 绿底) | ✅ | ✅ | ✅ | 全部 8 向无镜像接入，佩剑稳定在左腰 |
| **B4** | **主角（林青云）4 正向步态候选（S/W/N/E）** | `art_reference/lin_qingyun_walk_cardinal_retry.webp` (4×4 绿底) | ✅ | ✅（择优接入） | ✅ | S/N 采完整 4 帧交替步态；W/E 因侧面各列姿态接近，择优取步幅帧并与原生 `idle_W`/`idle_E` 交替衔接，全程严禁 `flip_h` |
| 基础 | 许褚 8方向静立候选（D4） | `art_reference/xu_chu_idle_eight_directions.webp` (2×4, 绿底) | ✅ | ✅ | ✅（候选） | **已记录**：原图 `S/SW/NE` 与 `N/NW/SE` 存在铜锤换肩；运行时严禁 `flip_h`；待后续单侧扛锤正式版 + 行走/战斗帧替换 |
| **B1** | **南华 / 于吉 / 左慈 立绘与站姿** | `art_reference/cloud_valley_elders_sprite_sheet.webp` (3列, 绿底) | ✅ | ✅ | ✅ | 采用 `preserve_muted_greens=true` 保护于吉青灰绿袖，零绿边；实机接入观星台并生成 3 枚头像勋章；仅 SE 单向（路人/隐士可先满足） |
| **B2** | **槐荫镇 NPC 5人（周伯/柳二娘/陈货郎/阿婆/阿顺）** | `art_reference/huaiyin_town_npc_sheet.webp` (5列×2行，绿底；阿顺固定上排 SE) | ✅ | ✅ | ✅ | 实机接入槐荫镇/醉月酒肆/百工药肆及 5 枚头像勋章，零绿边、无镜像 |
| **B2** | **黑风寨敌兵 4人（铁爪熊/盾匪/刀匪/弓手）** | `art_reference/blackwind_enemy_idle_sheet.webp` (4列×2行，SW 正斜 + NE 背斜) | ✅ | ✅ | ✅ | 保护弓手青绿衣，实机接入野外暗雷与古渡战棋及 4 枚头像勋章，零绿边、无镜像 |
| R30 | 主角/许褚 战斗攻击·技能·受击帧 | 39 张独立动作帧 | ✅ 部分 | ✅ 部分 | ✅ 部分 | SW/NE/SE 攻击与受击，许褚额外 NW 攻击；缺方向及施法/战吼仍降级 |

---

## 二、开场分镜静帧与可选短片（D5）

| 批次 | 资源项 | 规格与来源 | 已有参考 | 已接入实机 | 视觉验收 | 备注 / 现状 |
|---|---|---|---|---|---|---|
| **B1** | **S01 现代博物馆闭馆夜** | `art_reference/opening_s01_museum.webp` (2688×1512) | ✅ | ✅ | ✅ | 已缩放至 1600×900 接入 `s01_museum_hall.webp`，开场首镜即见真实手绘静帧 |
| **B1** | **S02 铜仪异响短片候选** | `video_reference/opening_s02_armillary_anomaly.mp4` (10秒候选) | ✅（候选） | ❌（待转码 `.ogv`） | — | 原生 Godot `VideoStreamPlayer` 不直放 MP4；代码已预留 `res://assets/video/opening_s02.ogv` 槽位，缺 `.ogv` 时自动使用正式手绘静帧 |
| B2 | S02 / S03 / S04 / S05 正式手绘静帧 | 目标 16:9 2D 分层手绘静帧 | ✅ | ✅ | ✅ | 四张独立手绘电影分镜，1600×900 WebP；保留原始字幕、镜头平移、跳过和可选视频槽。源图位于 `art_reference/opening_s02_*` 至 `opening_s05_*`。 |
| **B2** | **S04 三隐士祭仪可选短片候选** | `video_reference/opening_s04_observatory_anomaly.mp4` | ✅（新落盘候选） | ❌（待转码 `.ogv`） | — | `res://assets/video/opening_s04.ogv` 槽位就绪，无视频不影响静帧完整叙事 |

---

## 三、场景底图与模块化建筑/散件

| 批次 | 资源项 | 规格与来源 | 已有参考 | 已接入实机 | 视觉验收 | 备注 / 现状 |
|---|---|---|---|---|---|---|
| 基础 | 槐荫镇 4 栋斜视建筑（酒肆/药铺/民居/兵器铺） | `art_reference/town_buildings_sheet.webp` (2×2, 绿底) | ✅ | ✅ | ✅ | 独立 2:1 菱形碰撞 + Y-Sort + 接触阴影 |
| 基础 | 槐荫镇 / 古渡枯林 / 醉月酒肆 地表与室内图 | `assets/art_han25d/scenes/*.webp` | ✅（概念指导） | ✅ | ✅ | 纯 2D 空地表 + 模块化前景 |
| **B1** | **云谷观星台场景目标构图** | `art_reference/cloud_valley_observatory_target.webp` | ✅（仅构图参考） | —（严禁整图铺地） | ✅ | 仅用于指导模块化布局与色板，未直接当可行走底图 |
| **B1** | **云谷 6 件模块化散件（残浑仪/木桩/竹简石案/石灯/石阶/栏杆）** | `art_reference/cloud_valley_props_sheet.webp` (3×2, **洋红底**) | ✅ | ✅ | ✅ | **洋红抠色保留青铜铜绿**，零洋红边；全部带锚点、Y-Sort 与 2:1 菱形碰撞，木桩亦复用至教学战棋 |
| **R28** | **云谷观星台正式无人物空石坛底图** | `art_reference/r28_cloud_valley_ground_candidate.webp` (1600×900 等比 WebP) | ✅ | ✅ | ✅ | R28 正式替换旧占位底图，圆坛/浅土区/东南石阶与菱形碰撞边界实机对齐（见 `124`） |
| **B2** | **东汉十三州全景地形底图候选（统一世界坐标系）** | `art_reference/han_world_overworld_terrain.webp` (2720×1530 无文字) | ✅ | ✅（候选实装） | ✅ | 接入 `overworld_map.gd` + `WorldRegistry` 十三州 18 城校正坐标系；`M`/`Esc` 同坐标缩放切换总览，4 处可入节点以真实斜视建筑群地标呈现（远大于人物） |
| **B3** | **世界图三处独立外立面（云谷/槐荫镇/古渡枯林）** | `art_reference/world_location_exteriors_sheet.webp` (3列×1行，洋红底) | ✅ | ✅ | ✅ | 洋红抠色并做边缘粉边与水岸色溢净化，实装于 10880×6120 统一大世界（体积远大于人物），带实心碰撞与真实城门/渡口锚点 |
| **B3** | **槐荫镇 6 件散件（古槐/石龛/古井/木碑/粮车 + 像素精确树冠拆分）** | `art_reference/huaiyin_town_props_sheet.webp` (3列×2行，洋红底) | ✅ | ✅ | ✅ | 全面替换槐荫镇所有旧 SVG 散件；前景树冠直接由完整古槐上部 57% 像素精确拆出，零错位 |
| **B3** | **古渡战场干净底图（无烘焙棋盘）** | `art_reference/gudu_battlefield_clean.webp` | ✅ | ✅ | ✅ | 缩放至 1280×720 替换旧战棋背景，8×6 棋盘精准对齐中央荒土空地，障碍改用实装 B1/B3 散件（零 SVG） |
| **B3** | **大地图高清地表 6 材质砖与嵩山—汝南 1:1 近景地表** | `art_reference/world_terrain_tilesheet.webp` (3×2) | ✅ | ✅ | ✅ | 切出 6 块 512×512 无缝材质并按统一坐标系初期合成 2480×1780 近景地表（R41 已更新为 4308×3580），消除放大糊图与预绘糊城点 |
| **B3** | **槐荫双室内剖面（醉月酒肆 + 百工药肆）** | `art_reference/huaiyin_interiors_diptych.webp` | ✅ | ✅（去白底暗木框实装） | ✅ | 外圈白底洪泛抠净并嵌暗木古典渐晕框，匹配等距菱形地板与家具碰撞、比例缩至 `0.38` |

---

## 四、音频资产状态

| 批次 | 资源项 | 来源 | 已有参考 | 已接入 | 听感验收 | 备注 |
|---|---|---|---|---|---|---|
| **B5** | 槐荫镇市井配乐候选（Dawn Over the Gates） | `audio_reference/town_huaiyin_morning_market.mp3` | ✅（仅保留候选） | ❌（暂不设为正式BGM） | ⚠（00:21–00:29 含人声片段） | 制片人实听含少量人声，仅留候选不接入日常 BGM |
| **B5** | 云谷/古琴箫声配乐候选（Moon Over Pavilion） | `audio_reference/town_moon_over_pavilion.mp3` | ✅（仅保留候选） | ❌（暂不设为正式BGM） | ⚠（早先被评偏阴森） | 宁可暂静音也不将候选曲冒充正式城镇 BGM；保留 UI/战斗音效，待全新温暖纯器乐版 |

---

## 五、第九轮许昌核心城与郭嘉待补正式美术清单（第十轮已修两处地表欠账，正式定制图仍待补）

| 批次 | 资源项 | 当前临时替代方案（明确标注） | 已有参考 | 已接入实机 | 后续正式资产需求规格 |
|---|---|---|---|---|---|
| 已接入（许昌） | **许昌城池大世界独立外立面** | `xuchang_exterior` 独立汉城门楼与墙体 | ✅ | ✅（实机入口零偏差） | 已验收；原坐标、碰撞不变 |
| 部分完成 | **郭嘉（颖川奇佐）8向静立/行走与头像** | 独立八向静立及同身份头像：guojia（已替换候选） | ✅ 静立/头像 | ✅ 接入；动作待补 | 后续补行走帧，青白长衫、手持竹羽扇、文雅俊朗，严禁镜像 |
| 部分完成（许昌） | **许昌朱雀大街独立石板底图与司仓官署建筑** | 官署/书肆/茶亭/兵器铺独立建筑，地表仍用 `xuchang_urban_ground.webp` | ✅ 建筑 | ✅ 建筑已接入 | 后续可补专属石板底图 |
| 已接入（许昌·R28/R29） | **城西官仓暗院与司天暗脉蒙面私兵 3 人** | **R28 已实装暮色石院底图**（`xuchang_granary_yard_ground.webp` + `xuchang_granary_battle_ground.webp`）；**R29 已实装 3 名独立蒙面私兵 SW/NE 与头像**（`granary_captain`/`masked_halberdier`/`masked_crossbowman`，见 `132`） | ✅ 石院底图 + 3 敌兵 | ✅ 全部验收 | 后续可补攻击/受击帧 |

---

## 六、第十轮南阳宛城、宛西古驿与关羽（蜀汉首将）待补正式美术清单（绝不冒充定稿）

| 批次 | 资源项 | 当前临时替代方案（明确标注） | 已有参考 | 已接入实机 | 后续正式资产需求规格 |
|---|---|---|---|---|---|
| 已接入（南阳） | **南阳（宛城）大世界独立外立面** | `nanyang_exterior` 独立荆北郡城 | ✅ | ✅（实机入口零偏差） | 已验收；原坐标、碰撞不变 |
| 部分完成 | **关羽（解良义士/蜀汉首将）8向静立/行走与战斗帧** | 独立八向静立及同身份头像：guanyu（已替换候选） | ✅ 静立/头像 | ✅ 接入；动作待补 | 后续补行走 + 战斗斩击帧：红脸长须、绿袍金边、单侧稳定持青龙重刀，严禁换手与镜像 |
| 部分完成（南阳） | **南阳宛城街市与宛西古驿专属底图/驿站建筑** | 南阳茶肆/民居/药铺/兵器铺、博望战场及 **R28 宛西古驿独立建筑（`nanyang_west_post_station`）**均已正式接入验收；市街地表与古驿土路仍复用 | ✅ 建筑/古驿/博望底图 | ✅ 已接入 | 尚需南阳市街与古驿专属地表 |
| 已接入（南阳·R29） | **河东追捕校尉 / 长矛步卒 / 游哨 3 人** | **R29 已实装 3 名独立官差 SW/NE 与头像**（`hedong_pursuer_cap`/`hedong_spearman`/`hedong_scout`，见 `133`；无马长矛兵已诚实改称“河东长矛步卒”） | ✅ | ✅ 已验收 | 后续可补攻击/受击帧 |

---

## 七、第十二轮东吴首城「柴桑江口」、甘宁与鲁肃待补正式美术清单（严格不冒充定稿）

| 批次 | 资源项 | 当前临时替代方案（明确标注） | 已有参考 | 已接入实机 | 后续正式资产需求规格（对齐 `docs/WU_FIRST_CITY_PREP.md`） |
|---|---|---|---|---|---|
| 已接入（柴桑） | **柴桑水城大世界独立外立面** | `chaisang_exterior` 独立江东港口 | ✅ | ✅（实机入口零偏差） | 已验收；原坐标、碰撞不变 |
| 部分完成 | **甘宁（锦帆水侠 · 东吴首将）8向静立/行走与战斗帧** | 独立八向静立及同身份头像：ganning（已替换候选） | ✅ 静立/头像 | ✅ 接入；动作待补 | 后续补行走 + 突袭斩击帧：短打劲装、锦带铜铃、单侧持环首刀 |
| 部分完成 | **鲁肃（江东见证人）立绘与站姿** | 独立八向静立及同身份头像：lusu（已替换候选） | ✅ 静立/头像 | ✅ 接入；动作待补 | 后续补动作；温厚世家儒袍长须持竹简立绘/站姿与头像勋章 |
| 部分完成（柴桑） | **柴桑江口集市与水坞栈桥专属手绘底图 + 火油桶散件** | 茶寮/高脚木民居/药铺、火油桶/码头货箱、沙洲独立战场已上线；集市和水坞地表仍为过渡图 | ✅ 建筑/散件/沙洲底图 | ✅ 部分接入 | 后续江岸集市地表、木栈桥底图 |
| 已接入（柴桑·R29） | **伪商水贼督战 / 钩镰水手 / 火油掷手 3 人** | **R29 已实装 3 名独立江东伪商水贼 SW/NE 与头像**（`smuggler_captain`/`hook_sailor`/`oil_thrower`，见 `134`） | ✅ | ✅ 已验收 | 后续可补攻击/受击帧 |

---

## 八、第十七轮曹魏第三英杰「荀彧」与许昌屯田错籍案待补正式美术清单（严格不冒充定稿）

| 批次 | 资源项 | 当前临时替代方案（明确标注） | 已有参考 | 已接入实机 | 后续正式资产需求规格 |
|---|---|---|---|---|---|
| 部分完成 | **荀彧（颖川王佐 · 曹魏第三位可招英杰）8向静立/行走与战斗帧 + 头像** | 独立八向静立及同身份头像：xunyu（已替换候选） | ✅ 静立/头像 | ✅ 接入；动作待补 | 后续补行走 + 策术施放帧 + 独立头像：汉廷深青/月白尚书官袍、高冠俊雅、单侧持象牙朝笏，严禁镜像 |
| 待制（许昌·魏线） | **崔氏家宰与护田战豪奴 3 人（崔氏豪奴头目/豪强盾卫/豪强庄弩手）** | 候选别名分别复用 B2 `merchant_chen` 及 B2 `tiezhua_xiong` / `shield_bandit` / `forest_archer`（SW/NE，无镜像） | ❌ 待制作 | ⚠（复用候选） | 世家管事锦袍立绘 + 私庄家丁/庄弩手 SW/NE 战斗帧与独立头像 |
| 待制（北道预告） | **河内司马懿（高阶军师线索已自然开启，人物待北道邺城实装）** | 当前仅以许昌驿使递交【河内司马氏封缄密札】推进线索，未提前强行送入队 | ❌ 待制作 | —（待北道实装） | 后续邺城/洛阳废墟开放时补深玄紫金谋士 8 向立绘/战斗帧与头像 |

---

## 九、第十八轮东吴第二名将「鲁肃（子敬）」可入队扩展正式美术欠账（绝不冒充定稿）

| 批次 | 资源项 | 当前临时替代方案（明确标注） | 已有参考 | 已接入实机 | 后续正式资产需求规格 |
|---|---|---|---|---|---|
| 部分完成 | **鲁肃（江东长者 · 东吴第二位可招名将）8向静立/行走与战棋策术帧 + 头像** | 独立八向静立及同身份头像：lusu（已替换候选） | ✅ 静立/头像 | ✅ 接入；动作待补 | 后续补行走 + 后勤施策帧 + 独立头像：温厚世家宽袍大袖、微须儒雅、单侧持青竹筹简/玉算，严禁镜像 |
| **已接入（柴桑·R28）** | **柴桑平粜义仓与商船联营散件** | **R28 已正式接入** `chaisang_grain_shed`、`chaisang_trade_sign`、`chaisang_rice_boat`（集市与栈桥双水面停泊，`125`/`126` 视觉验收通过） | ✅ | ✅ | 已完成接入与水线验收 |

---

## 十、第二十二轮蜀汉第二名将「赵云（子龙）」与南阳博望坡道正式美术欠账（严禁冒充定稿）

| 批次 | 资源项 | 当前临时替代方案（明确标注） | 已有参考 | 已接入实机 | 后续正式资产需求规格 |
|---|---|---|---|---|---|
| 部分完成 | **赵云（常山游龙 · 蜀汉第二位可招名将）8向静立/行走与长枪战斗帧 + 独立头像** | 独立八向静立及同身份头像：zhaoyun（已替换候选） | ✅ 静立/头像 | ✅ 接入；动作待补 | 后续补行走 + 长枪突刺战斗帧 + 独立头像：白袍银甲青带、俊朗英气、单侧稳定持亮银涯角长枪，严禁换手与镜像 |
| 部分完成（南阳·博望） | **博望截道游骑 3 人（游骑将 / 轻枪游骑 / 骑射斥候）与博望流民** | 三个敌人独立SW/NE及头像、博望专属战斗底图；流民暂复用 | ✅ 敌兵/底图 | ✅ 3敌兵与战场 | 待补博望流民与动作帧 |

---

## 十一、第二十三轮东吴第三名将「吕蒙（子明）」、三卷兵书与周瑜高阶线索正式美术欠账（严禁冒充定稿）

| 批次 | 资源项 | 当前临时替代方案（明确标注） | 已有参考 | 已接入实机 | 后续正式资产需求规格 |
|---|---|---|---|---|---|
| 部分完成 | **吕蒙（白衣学将 · 东吴第三位可招名将）8向静立/行走与破甲斩击帧 + 独立头像** | 独立八向静立及同身份头像：lumeng（已替换候选） | ✅ 静立/头像 | ✅ 接入；动作待补 | 后续补行走 + 白衣渡江斩击帧 + 独立头像：月白轻袍嵌江东护甲、儒雅干练、单侧稳定持环首儒将刀，严禁镜像 |
| 部分完成（柴桑·沙洲） | **沙洲伏兵 3 人（沙洲水贼头目/长篙水匪/芦苇暗弩手）与建业水师急使** | 三敌人独立SW/NE及头像、柴桑沙洲专属底图；急使暂复用 | ✅ 敌兵/底图 | ✅ 3敌兵与战场 | 待补建业水师急使和动作帧 |
| 待制（东进预告） | **建业周瑜（高阶军师线索已自然开启，人物待建业线实装）** | 当前仅由建业水师急使呈递【建业焦尾琴笺】推进线索，严格不提前自动入队 | ❌ 待制作 | —（待建业线实装） | 后续建业水师大营开放时补俊朗银白赤金都督 8 向立绘/战斗帧与头像 |

---

## 十二、历史提交 `f73517d` 与 R24 正式美术、动作及街景修整总账

> **重要状态刷新**：提交 `72affdd` → `f73517d` 已集中补齐 7 名可招募名将独立八向静立、6 种地域敌兵独立 SW/NE 战斗静立与头像、许昌/南阳/柴桑独立大世界外立面与城内专属建筑、地域战斗空地表及开场 S01–S05 全部 5 张正式插画；上文第五至十一节中对应的“复用候选”项现已按本节正式状态取代（保留上文作为历史追溯）。

| 类别 | 资源项 | 历史状态（`f73517d` + R24） | 已有参考 | 已接入实机 | 视觉验收 | 剩余缺口 / 备注 |
|---|---|---|---|---|---|---|
| **主角步行** | **主角（林青云）8向静立与8向步态** | R24 重校全 8 向躯干中轴脚点（消除 5–11px 晃头与 2px 站走跳变）、E/W 改为步幅首帧起走、升级柔边径向接触阴影、新增斜向松键防侧闪与撞墙止步 | ✅ | ✅ | ✅ | 实机正常镜头连续帧 (`103`) 与 `dev_anim_audit.tscn` (`106`) 通过；R30 后部分攻击/受击已接入，余方向及施法见本文顶部 |
| **许褚步行** | **许褚 8向静立候选与 SW 4帧步行试制** | 8 向静立保留（仍带原表换肩欠账）；**SW 4帧新候选经导演审核因三头身漂移为近写实长身及 1/3 格前脚相似判定不入库** | ⚠（退回重制） | ❌（严禁伪装） | ❌ | 规格已更新至 [XUCHU_SW_WALK_SPEC.md](XUCHU_SW_WALK_SPEC.md)，可复用 `dev_anim_audit.tscn` (`107`) 随时验收 |
| **7 名队友** | **郭嘉 / 荀彧 / 关羽 / 赵云 / 甘宁 / 鲁肃 / 吕蒙 独立8向静立 + 独立头像** | 提交 `72affdd` 已全部实装为独立正式 8 向静立与专属头像（不再复用左慈/南华/于吉/许褚/匪兵候选） | ✅ | ✅ | ✅ | **待补**：7 名队友各自 8 向行走帧与战斗攻击/技能/受击帧 |
| **6 种敌兵** | **博望游骑 3人 + 沙洲水匪 3人（SW/NE + 独立头像）** | 提交 `e72fd8f` 已全部替换为独立地域敌兵造型 | ✅ | ✅ | ✅ | 待补攻击/受击帧与其余城市专属敌兵 |
| **城景与建筑** | **许昌/南阳/柴桑独立大世界外立面 + 15栋城内专属建筑 + 地域战棋底图/火油桶** | 提交 `4841a90`/`e576c9a`/`94db4d6`/`a1dfba7` 实装；**R24 修复南阳街市布告栏压药铺/茶肆阿娘站错铺及许昌古井压兵器铺/驿使名牌被屋檐裁切/书肆入口对齐缺陷** | ✅ | ✅ | ✅ | 实机 `104`/`105` 复审通过；建筑/角色已统一柔和径向接触阴影 |
| **开场插画** | **开场 S01–S05 全部 5 张正式手绘静帧** | 提交 `f0c7c2c` 已替换全部 4 张过渡占位，5 幕开场全正式插画 | ✅ | ✅ | ✅ | S02/S04 可选 `.ogv` 短片槽保留增强项 |
| **日常音乐** | **城镇/大世界温暖纯器乐 BGM** | 沿用暂留白静音策略（含人声/偏阴森旧候选不转正），仅保留 UI/战斗音效 | ⚠（旧候选弃用） | ❌ | — | 待后续全新温暖纯器乐定稿 |


## 12月27日美术专项（阶段一）
- 关羽、赵云、吕蒙、郭嘉、甘宁、荀彧、鲁肃：独立八向静立图与同身份头像，由 Nano Banana 3 生成，洋红抠色并审阅脚点与方向；art_reference 和 docs/screenshots/art_*_idle_audit.webp 存档。已替换对应队伍、剧情与NPC引用。行走和攻防/技能动作仍欠账，未冒充完成。
- 许褚 4×4 行走首版仅作候选：多格脚步重复、SW末帧转为S，不予接入；已归档原图，重试两方向细化步态。
- 许褚 2×4 二次候选已审阅原图：方向一致但第2/4格实为重复步态，两次跨步未可靠交换承重腿。已归档候选，暂不冒充真实行走循环；优先独立城镇外立面。
- 许昌、南阳、柴桑：独立外立面已接入大世界，替代槐荫/古渡调色复用；三座入口按原有世界坐标精确对齐（实机 gate_error=0），保留原有行走、碰撞、进入逻辑与世界比例，移除临时巨型门灯；三城实机截图与抠图审计见 docs/screenshots/art_city_*_in_game.webp 和 art_three_city_exteriors_audit.webp。
- 柴桑沙洲水贼头目/长篙水匪/芦苇暗弩手及南阳博望游骑将/轻枪游骑/骑射斥候：6个独立人物的SW/NE战斗待机精灵和匹配头像全部接入，原有数值、技能、剧情保持不变；未生成攻技、移动动作。运行定向检查 ENEMY_ART_ERRORS=0 (6 enemies)，审计图 art_sandbar_enemy_audit.webp、art_bowang_enemy_audit.webp。
- 第三批：真实油桶、粮袋、码头货箱/缆绳桩已接入，油桶替代染色古井，粮袋及货箱替代部分旧粮车/木案；博望救援与柴桑吕蒙沙洲战新增独立无格1280×720战场底图。两处战棋实机截屏棋盘均完整落在可行走地面，油桶数量及脚点、碰撞不变；REGIONAL_ART_ERRORS=0、REGIONAL_PROP_ERRORS=0。其他战场及剧情数值不改。
- 第四批（南阳）：茶肆、民居、药铺、兵器铺四个独立建筑已按原场景比例、碰撞及位置接入。实机南北街市截图及抠图审计完成，CITY_BUILDING_ERRORS=0；柴桑首版茶寮/药铺近似复用南阳，拒绝接入，重新生成。
- 第四批（柴桑/许昌）：柴桑改用茅草布棚茶寮、二层高脚民居、白墙L形药铺；许昌司仓官署、文渊书肆、茶亭、兵器铺，移除孤立重复布告栏并微调书肆图层对齐旧入口。原有行走、碰撞、剧情入口与坐标不变。场景建筑与散件的硬菱形阴影替换为柔和接触阴影（不改碰撞）。11栋三城独立建筑总计实机验证无误，CITY_BUILDING_ERRORS=0；三城南北实机图已更新。

### R31 大地图遮挡与室内镜头

沿用现有外立面、树与室内图。城墙和树木仅在挡住主角时局部淡出，保留碰撞与 Y 排序。[城背绕行](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/140_r31_detour.webp)和[续玩回酒肆](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/141_r31_resumed.webp)已在 1280×720 检查。酒肆镜头改按室内图尺寸居中，门、人物和桌案位置不变。

## R35 槐荫借碗 · 复用验收

复用原槐荫井架、R27 粗陶碗空碗与小米粥图集、百工药肆内景原画中的药碾和现有人物头像。井沿初见一只碗，回访结案两只，只有熬粥路线使用盛粥帧。检查了[初见](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/149_r35_well.webp)、[回访](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/151_r35_return.webp)和[药肆居中构图](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/153_r35_shop.webp)。碗底朱痕、暗匣与旧账由调查对白呈现，现有粗陶碗没有独立豁口特写。脚夫护送用现有避敌步数反馈，暂无同行队列动画。本次没有新增或替换正式美术。

## R37 许昌旧灯签 · 复用与待补说明

- **正式复用（零临时占位、零新增 NPC 凑数）**：复用许昌朱雀大街既有正式 `stone_lantern`（东石灯）、城西官仓暗院既有正式 `grain_sacks`（粮袋堆）、文渊书肆既有内景 `shop_interior_han25d.webp` 画面中的石槽及既有周文/阿婶/荀彧/郭嘉/主角头像；东石灯结案后的夜间暖光采用纯 2D 径向 `GradientTexture2D` 柔晕叠加，文渊书肆同步沿用 R31/R35 的室内 `1280×720` 居中镜头限位。
- **本轮验证状态**：全程采用 `--headless --audio-driver Dummy` 无头自动化验通 97 条逻辑与交互检查，**未启动图形窗口，因此东石灯暖晕位置/观感、三处近距悬停文字排布及文渊书肆居中构图尚待后续 1280×720 实机抽查视觉验收**。
- **后续可选增补素材（非阻塞，已登记 `MISSING_ART_SPEC.md`）**：
  1. 朱雀街东石灯旁「灯下粗茶壶 / 商情便签 / 义塾竹简」微型叠件（当前由暖晕与对白呈现）；
  2. 西仓粮袋缝「红绳油纸抄卷 / 方胜纸条」可见小物件（当前依附既有 `grain_sacks` 交互提示呈现）；
  3. 许昌文渊书肆独立内景底图（当前与槐荫百工药肆共享 `shop_interior_han25d.webp` 暖色调变体，远期可替换为书架/墨槽专属汉风书肆内景）。

## R38 柴桑半块船牌 · 复用与待补说明

- **正式复用（零临时占位、零新增 NPC 凑数）**：复用柴桑江口集市既有正式 `chaisang_grain_shed`（平粜义仓粮棚北檐）、柴桑水坞栈桥既有正式 `stone_railing`（东栈桥北石栏）与 `grain_cart`（旧粮车底匣），以及既有老船夫/甘宁/鲁肃/主角头像；雾夜引航灯与锦帆铃灯暖光采用纯 2D 径向 `GradientTexture2D` 柔晕叠加。
- **本轮顺带修复**：为 `chaisang_dock_pier.gd` 铺底江水 `ColorRect` 补设 `MOUSE_FILTER_IGNORE`，避免吞掉栈桥场景上的鼠标点击。
- **本轮验证状态**：全程采用 `--headless --audio-driver Dummy` 无头自动化验通 94 条逻辑与交互检查，**未启动图形窗口，因此北石栏暖晕位置/观感及三处近距悬停文字排布尚待后续 1280×720 实机抽查视觉验收**。
- **后续可选增补素材（非阻塞，已登记 `MISSING_ART_SPEC.md`）**：东栈桥北石栏/粮棚檐下的「半块杉木船牌、新麻绳卷、雾夜防风灯与锦帆小铜铃」微型叠件（当前由暖晕与对白呈现）。

## R39 宛西半卷左氏 · 复用与待补说明

- **正式复用（零临时占位、零新增 NPC 凑数）**：复用宛西古驿既有正式 `scroll_table`（案几）、既有古驿老掌柜/博望流民阿嫂/解良苦主阿伯/茶肆阿娘/周文/关羽/赵云/主角头像；新增 3 件独特饰品（【春秋义节印】【常山信马符】【宛西旧驿结】）与 1 门主角秘技（【三舍蓄锋斩】）直接沿用既有纯 2D `HanIconBadge` 图标体系。
- **本轮验证状态**：全程采用 `--headless --audio-driver Dummy` 无头自动化验通 90 条逻辑与交互检查，**未启动图形窗口，因此案几近距提示排布、新饰品与新秘技在菜单中的视觉观感及战中施放演出尚待后续 1280×720 实机抽查**。
- **后续可选增补素材（非阻塞，已登记 `MISSING_ART_SPEC.md`）**：古驿案几桌面微型叠件（半卷《左氏》竹简、青铜驿符旧印与油布全卷）。

## 蜀线第三英杰（张飞）与诸葛亮线索 · 前置资产门禁（规划文档维护）

- 详案已沉淀至 [SHU_HERO3_ZHUGELIANG_DESIGN.md](SHU_HERO3_ZHUGELIANG_DESIGN.md)，本轮仅做设计筹备，未改动游戏运行时代码、未提前塞入占位角色或空城。
- **当前阻塞资产**：`zhangfei` 独立 8 向静立与头像、`xinye_exterior` 大世界外立面及新野街市底图/建筑（均未生成，已记入 `MISSING_ART_SPEC.md` 第五节）；隆中青衣童子初期可透明复用既有正式 NPC，诸葛亮本人 8 向资产留待隆中/襄阳开放轮次。

### R41 许昌至南阳局部地形

- 已接入并实机查看 [野地](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/155_r41_field.webp)、[城外行走](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/157_r41_travel.webp)和[总图](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/160_r41_atlas.webp)。沿用六张地表砖、原有城池外立面、槐树、粮车、路牌、石龛和石灯。无新增外部生成图。相同树形重复可见，留待玩家复查。
- 已导入的项目副本执行 `godot --headless --audio-driver Dummy -s res://tools/build_hd_local_terrain.gd` 可重建 4308×3580 的 `songshan_runan_hd_terrain.webp`（5,517,914 字节），随后重新导入。水岸共用 WorldRegistry 数据。许昌、南阳门址和碰撞以 R41 为准，实机三城入口贴图偏差均为 0。新野仍未接入。

### R43 槐荫镇

[槐荫样板说明](R43_HUAIYIN.md)列明取景、人物复用与缺口。沿用槐荫酒肆、药铺、民居、铁铺及现有院墙民居、木楼、粮棚、生活道具、三种地表纹理。室内继续用酒肆和药肆各自的图。居民服色变化及已有朝向降级已接入，尚无专用劳作动作或完整行走帧。所有新组合均待玩家视觉验收，没有新增外部生成图。

### R43 近景资产精修候选（玩家复验前）
- 槐荫街面六类建筑、古槐、酒肆/药肆室内 2× Real-ESRGAN，九张 WebP 已接入，仅替换渲染纹理，世界几何不变。
- 鲁记铁铺室内：原创新图 4K，游戏用 2560×1440 WebP，新增可进入场景。实际门口、视觉与行走待玩家验收。
- Lyria 4 原创循环 BGM：街巷、酒肆、战斗三首 OGG，已接入，待玩家听感验收；旧不合格候选未重新启用。

### R45 槐荫西巷与缪家陶院

- **已接入，待玩家视觉验收**。沿用 `huaiyin_hd/tea_tavern.webp` 的杆、饰边和流苏，在槐荫场景内补红底酒字。封口桶复用 `props/oil_barrel.webp` 并加酒封。住宅半开门、木晾架和铺石为局部绘制。院内复用高清住宅、古槐、石栏、石灯和地表纹理，陶碗取自 `props/zhou_empty.webp` 与 `props/xuchu_bowl.webp`。缪小满借用 `liu_erniang` 的静立形象调色，未新增动作或调用生图服务。
- **精修缺口**。独立手绘酒幌建议透明 WebP 160×400，沿用现有酒肆右檐旗面朝向和杆头挂点。陶家开门立面参考 `huaiyin_hd/residence.webp`，1120×1070，台阶、脚点和檐线保持原位。木晾架可按透明 WebP 288×192 制作，2:1 斜俯视，碗单独分层以保留翻碗状态。缪小满与缪伯仍缺专属职业造型。以上均未出独立新画稿。

### R46 槐荫街坊

- **已接入，未视觉验收**。陈货郎的形象和头像留给药肆内的掌柜。陆九暂用 `sandbar_oarsman`，满斗和禾儿暂用 `courier_ashun`，陶青暂用 `liu_erniang`，按职业调色定点。沿用 `dock_cargo`、`grain_sacks`、`stone_railing` 和 `scroll_table`，晾线和家书红绳为局部绘制。未生成新图。
- **待补**。优先陆九的卸药扁担、禾儿的旧车绳、满斗的粮斗和赵翁的笔砚造型。建议参考 `assets/art_han25d/chars/` 同姿势脚点和约 220 px 人物高度，独立透明 WebP，先做 SE/SW 静立，职业物件不遮面。卸货、写信、拣药、巡街需独立动作帧，缺行走资源时保持定点。

### 2026-12-29 · R49 后槐荫镇独立美术候选（非新增轮次）

| 候选 | 资产路径（`assets/art_han25d/huaiyin_hd/`） | 状态 |
|---|---|---|
| Muse 陶家半开门民居 | `residence_half_open_muse.webp`（1120×1070） | 与原民居并排验看，门洞、原石阶和外观相近；仍需叠图复核入口、脚点和遮挡。保留原图不覆盖。 |
| Muse 独立空晾碗架 | `pottery_drying_rack_muse.webp`（288×192） | 两层空架可辨，透明间隙保留；碗依旧由游戏独立叠放，入场时核对架高和碗锚点。 |
| Gemini Nano Banana 3 独立酒字幌 | `wine_banner_gemini.webp`（160×400） | 真正独立杆、布、流苏，保留赭红色与酒字；保持原比例内接画布，后续核对酒肆右檐挂点和朝向。 |

三项母版真实下载；Muse ZIP 内含透明 PNG，边缘仍见洋红溢色，已进行去色溢、保留比例及透明 WebP 转码；Gemini JPEG 进行洋红色键处理。双背景人工检视合格为**待接入候选**，不是地图/运行时验收。三项合计约 995 KiB，本轮仅添加资源，不改变现有场景引用、机制、存档或 R49 基线。原始母版另行在本机美术候选目录归档。


第二批 Muse：
- `art_reference/miao_pottery_interior_muse_reference.webp`（2688×1680）：陶匠居所剖面构图、中央留空、木案/架/床靠墙；**仅空间设计参考**，门口前墙需独立遮挡层，不能把缩略整图当可行走地图。
- `assets/art_han25d/huaiyin_hd/pottery_workbench_muse.webp`（384×256）：木台与陶轮泥坯独立道具，已去洋红边、双色底检视，透视校正使陶坯略扁但仍可辨；实际比例和摆位待验。
- Gemini 首版缪家父女 2×2 静立候选：朝向和身份基本符合，但人物约五六头身、视角偏平视，与游戏三至三点五头身斜俯视不符，退回重做；第二次输出仍与首版近乎相同，未归档；追加现用 `huaiyin_town_npc_sheet.webp` 作为直接体型与画风锚点后第三版达到约3.5–4头身，父女围裙、发型、鞋履与两向身份基本一致，SW/NE方向清晰。2048×2048母图实下载，四格切分、洋红色键及去溢色、统一160×232透明画布（父220px/女210px，底部6px留边），双色底检视通过。四张 `assets/art_han25d/huaiyin_hd/miao_bo_{SW,NE}_candidate.webp`、`miao_xiaoman_{SW,NE}_candidate.webp` 已归档，作为静立候选而非八向或步行动画。实际站位、脸部比例、锚点需入场复核。


第三批 Muse：
- `assets/art_han25d/huaiyin_hd/sangniang_clothesline_muse.webp`（480×360）：双木柱石座、绳与三件晾物；线/柱脚方向约0.3而非严格0.5，适合非轴对齐街巷自由摆件，若实际场景对齐要求严格，需重新生成而不是拉伸。完整柱脚和织物保留，增高画布按原比例内接。
- `assets/art_han25d/huaiyin_hd/zhao_writing_desk_muse.webp`（360×220）：独立笔砚、竹简、红绳家书置案，符合赵翁区域辨识；木案斜视较贴近现有资源。两张均清理洋红边并双色底检视，通过候选筛选。
- Gemini 陆九、满斗首版人物比例/职业设计基本匹配，但右列出现扁担与粮斗镜像换手，返修第二版仍换肩且满斗头巾消失；单独重生的右向图实际仍朝左，均拒收。保留首版两张合格SW静立，`lujiu_SW_candidate.webp`、`mandou_SW_candidate.webp`（240×232透明画布，陆九220px/满斗215px，底边6px），扁担药箱、粮斗、完整脚点双色底检视通过。暂不具备SE图，不可镜像充数。


第四批：
- Muse 四种地表贴花：`ground_moss_stone_muse.webp`（320×208，苔藓碎石），`ground_wet_puddle_muse.webp`（320×200，水洼湿泥），`ground_weeds_leaves_muse.webp`（320×200，杂草枯叶），`ground_worn_stone_edge_muse.webp`（384×208，石板尘土过渡）。均为 `assets/art_han25d/huaiyin_hd/` 中透明叠置候选。原包已实际下载；保持原比例、侦测透明边并清理色溢，杂草泥底和尘土过渡额外柔化边缘。不当作碰撞路障或完整地图，石板边缘搭接、色差、比例和遮挡需进场确认。
- Gemini 禾儿、赵翁真实 SW 单方向职业静立：`heer_SW_candidate.webp` / `zhaoweng_SW_candidate.webp`，160×232 透明画布，人物高215/210px、底边6px。蓝色短衣车绳与灰褐长衣竹简区分两人，双色底检视通过。非完整八向、步行或交互动画，不用镜像冒充。
- 截至本批共有18张透明WebP候选（10环境、8人物方向）及1张室内空间参考。未挂入运行时、未改变R49基线或评分，待晚间玩家验收后按实际摆位及方向需要接入。

第五批：
- Muse `cart_wheel_repair_muse.webp`（256×320）、`cart_repair_toolbox_muse.webp`（256×232）：旧木轮、支架、木槌与半开木箱、车钉木楔麻绳，透明散件，下载原包后去洋红边、保持原比例并双色底检视通过。箱体短边略偏陡，摆入修车场前核对脚点和比例，不能挡通路。
- Gemini 杜衡/阎五首版比例偏长，退回；第二版仍复用首版；重新上传正式NPC图集后第三版头身更紧凑、服饰和职业物件保持，杜衡NE背斜向、阎五SW正斜向均符合现有站位。`duheng_NE_candidate.webp`、`yanwu_SW_candidate.webp`（160×232，身高215/220px，底边6px），实下载、色键切图、双色底检视通过。非完整动作序列。
- 截至第五批22张透明WebP候选（12环境、10人物方向）及1张室内参考，仍未改场景或评分。

## R50 接入与专项图形检查（2026-12-29）

- 前五批22张透明WebP由候选转为**已接入、待玩家验收**；8位居民10个真实静立方向注册至 manifest（缪家父女SW/NE，陆九满斗禾儿赵翁阎五SW，杜衡NE），不使用旧衣染色遮盖本来职业色，不镜像或冒称可行走。互动 ID、存档键与对白不变；其余居民仍需专属素材。
- 半开门民居保留原2x图布、脚点与碰撞；酒字幌局部遮去旧茶旗，不改其他建筑；新晾架保留三碗独立图层与翻碗标识，陶院加入泥坯工作台。修车场和代笔摊增加旧木轮、工具箱、书案，桑娘附近独立晾衣线移至后巷路外。四种地面贴花少量叠加且不参与碰撞。陶院室内概念图仍仅参考，未增加正屋入口。
- 用户本次明确要求跑一轮槐荫镇测试，故在**隔离副本、Dummy 音频、独立存档**中运行 Godot 4.8 图形专项。非全套测试，无永久新增测试脚本。验证街面出场与六门槛寻路连通，实装NPC资源、阎五近距对话、陶院/酒肆/药肆/铁铺进出（选取可达点触发真实交互处理函数，未模拟全程人工鼠标行走）、翻碗标记及中间碗画面切换、护粮后禾儿；无脚本报错，最终摆位复查退出码0。第一版见碗悬空、贴花像补丁、晾衣架偏近路，第二次校正碗架轴线、贴花尺寸及透明度，最后修正三碗共同落点和晾衣线位置。
- 留存真实图形快照（已转有损WebP）：[酒肆远景/酒幌（临时放远镜头，仅验图）](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/r50_banner_overview.webp)、[陶院三只碗落在架上](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/r50_yard.webp)、[桑娘晾衣线及修车场](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/r50_clothesline.webp)、[赵翁书案](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/r50_desk.webp)、[护粮后禾儿](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/r50_heer_post.webp)。
- 未实测玩家的旧存档、完整长程手感、全部剧情及音乐。槐荫镇未合格，不提升R49基线45/20/15、不扩城；R54复审不变。

### R50 同版尺度校准
- 玩家指出醉月酒肆远镜截图人和物件比例不协调。独立校准酒桶（0.66原倍率）、石灯（0.66）、粮袋（0.76）、货箱（0.78）、粮车（0.70）、训练木人（0.63）、独立修车木轮（0.43→0.30）、陶院石灯（0.4→0.29），碰撞与影子按新尺寸同步收缩。主角约106世界像素高，大酒桶画布约62.5%，近路石灯约75%，满载粮车约137%，木轮约90%；不同挂件裁边下可见高度略小。不缩放房屋、树木、门槛、角色或正常1.55镜头；房屋绘死在原画的家具仍需后续按玩家反馈重绘。
- [正常镜头](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/r50_scale_normal.webp)、[同一取景远镜前后对比的新版](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/r50_scale_overview.webp)、[修车场](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/r50_scale_repair.webp)、[陶院](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/r50_scale_yard.webp)。隔离图形复查验证实际资源尺度、正常镜头、六门槛路径及陶院进出，退出码0、无脚本错误。以上替代先前R50截图的尺度判断，仍待玩家实玩验收，不计新轮次，不改45/20/15基线。

### R50 同版接地校准
- 玩家指出人物脚底悬浮。核验主角八向原图脚点与透明像素底边相差2源像素，新增居民10张静立统一脚点距最底不透明像素1源像素；未恶意下移人物或修改碰撞。问题主要是近景接触阴影过淡、站立整体浮动。槐荫镇/陶院及店内局部启用更清晰的浅椭圆接触影，贴近脚掌；静立取消垂直浮动，行走保留真实步态帧、取消额外跳动。其他城镇、战斗、引擎全局默认效果不变。
- 隔离图形验证八向静立真实脚点、20名街坊无额外上下浮动、步态帧无额外跳动、进陶院后接地模式正常，退出码0。见[酒桶原取景](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/r50_ground_contact_same.webp)、[路面和赵翁](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/r50_ground_contact_clear.webp)、[陶院](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/r50_ground_contact_yard.webp)。玩家验收待定，不另算轮次、不改分。

### R51 正屋素材核查

现有酒肆、药肆、铁铺室内为带固定商铺陈设的整图，陶院正屋图为参考，不具备可独立摆放的住宅墙面和地板。工作台与碗架可沿用，但缺住宅地板、斜视墙面与门框、床榻和桌柜等生活陈设。建议提供与现有 2:1 斜俯视和 `huaiyin_hd/residence.webp` 一致的独立透明 WebP，墙面及家具分别分层，门槛和脚点明确。室内按现有铁铺 1280×720 视口构图，实际资源尺寸可按该视口及近景比例设计。现有 `art_reference` 的陶院空间参考只供布局参考。素材到位后再设计碰撞、出入口、M 地图与可回访生活内容。

### R53 缪家正屋

导演提供的 Muse 与 Gemini 正屋素材已初审、去背并转为透明 WebP。本轮从 `pottery-house-r53/` 原样复制到 `assets/art_han25d/huaiyin_hd/`，共 1,254,752 字节，八件均与来源逐字节一致。下列名称省略 `miao_house_` 前缀与 `.webp` 扩展名。[正屋脚本](../scripts/world/huaiyin_potter_house.gd)登记摆位与碰撞。参考图 `art_reference/miao_pottery_interior_muse_reference.webp` 仅用于空间参考。

| 部件 | 原图尺寸 | 实装方式 |
|---|---|---|
| floor | 840×503 | 等比 0.72 单片铺地。按顶面斜轴画可走区，厚边留在外沿 |
| wall_left、wall_right | 512×640、508×640 | 等比 0.60，后角对接，脚线沿地板两侧。左右为建筑结构镜像配对，直接使用已交付的两张图 |
| door | 410×640 | 等比 0.28，门槛与两侧立柱分开，门柱有碰撞，遮挡角色时沿用局部淡出 |
| bed、cabinet、table | 480×319、320×294、400×298 | 等比 0.36、0.34、0.29，分别设脚点、占地、点击位置及靠近点，家具随脚点排序 |
| mat | 400×209 | 等比 0.32，贴地可走，可给小客人留座 |

沿用 R50 半开门立面、修坯工作台、父女专属静立与脚底接触影。第三只碗复用 `zhou_empty` 和 `zhou_millet` 的单碗区域，柜顶和案上的碗随家具一起排序。小雀与泥珠的细节由调查文字表现，未新增人物或单独雕花图。

**验证边界**　核对了透明标记、尺寸、来源文件、Godot 4.8 资源导入及隔离静音标题预载。没有进入正屋实玩，台阶命中、家具比例与遮挡、落脚、双层回返、两种留座选择及存档续读待玩家确认。快速退出仍有 S03 的两项音频占用报告。

### R56 晚间美术候选交接

2026-12-29 17:45 交接历史，R56 本体提交 96e90e8。下表是当时初审候选，随后制片人要求立即接入，最新运行时状态以[下一节](#r56-同版十五张美术接入)为准；不计 R57、不调整 R54 45/20/15 基线。原素材及压缩包独立留存，晚间在另一台电脑接续时以交接包 `evening-art-candidates-r56.zip` 为准；不直接覆盖项目现有资源或使用旧主包。

| 候选 | 来源与质量 | 规格 | 待接入检查 |
|---|---|---|---|
| 许褚 `walk_SW_0..3.webp` | GPT 参照正式 idle_SW，四帧同侧扛锤，左右腿交替可读；Muse 多次试制同腿，拒收 | 4 张，224×280，脚点 (112,265)，建议 8 FPS | 实机核对连续步态、镜头尺度、鞋底落地和循环，不镜像补七向 |
| 许褚 `hit_NW_0..2.webp` | GPT 参照正式 idle_NW、attack_NW_0、hit_NE_1（后者仅作受击节奏）；三帧退缩、后仰、站稳，锤在同侧 | 3 张，352×300，脚点 (160,275) | 统一实际大小、确认锤头未裁、受击时贴地及回到静立/战斗状态 |
| 阎五 `yanwu_check_wheel_candidate.webp` | Muse 依现有阎五原图，固定弯腰工作姿态，独立图，尚非完整劳作动画 | 1 张，192×232，脚点 (96,226) | 同既有木轮道具组合并保持脚点、遮挡与可点击性 |
| 桑娘 `sangniang_labor_candidate.webp` | Muse 返修使用当前复用的柳二娘正式 SW 图，服饰与形象匹配；第一版拒收。固定整理布姿态，不是搓红线或步态 | 1 张，160×232，脚点 (80,226) | 与晾线处摆位、可交谈时的姿态切换，不重复画道具 |
| 林青云 NW 攻击与受击 | Muse 两组三帧原图和透明格已保存，但攻击第 2 帧持剑手疑似换侧、受击第 3 帧朝 NE 漂移 | 暂不纳入交接包 | 已要求定向返修两格；其余四帧保留候选，整套通过后统一注册 |

入库时先核查 `candidate_manifest.json` 和包内 `SHA256SUMS.txt`、脚点与游戏注册方式，等比缩放、避免自带地面影，保留原场景碰撞。包内九张候选只记录视觉初审；未运行游戏、未提交游戏代码，真实动作与布局待后续实机复验。完整任务仍见 [待补清单](../MISSING_ART_SPEC.md)。

### R56 同版十五张美术接入

**18:05 同版后续预置**：`assets/art_han25d/huaiyin_hd/letter_event/` 中共8张透明WebP，禾儿 SW 持信/伸手/松手3帧、阿婆 NE 接信/解圈/摊开3帧（Muse，240×232，脚点120,226），折好/展开红绳家书2件（Gemini，96×64，底心48,60）。对照正式人物图及切图预览，身份、动作阶段与脚点合格，宽画布避免截断手信。Gemini 无信书案另1张，经实际原图局部编辑返修，360×220 同尺寸视觉比对通过；护粮后替换案面，按原标记显示展开、系好或取走，碰撞和脚点不变。隔离导入通过。母子动作仅预置，未注册事件动画，不算验收或新基线。

制片人要求在回家前由导演直接接入，不等待 R57。上述九件候选与 Muse 林青云返修后的六帧统一复制到正式资源目录，并注册运行时 manifest：
- 许褚 SW 步行 4（224×280, foot 112,265）、NW 受击 3（352×300, foot 160,275），后者不修改原 NW 攻击。仅 SW 使用真实步态，另外七向仍使用各自静立，避免部分步态导致角色转错方向。
- 林青云 NW 攻击与受击各 3（320×264, foot 160,246），修正版确认攻击命中右臂跨身、受击站稳维持 NW，初版问题帧未注册。两套按各自统一比例归一。
- 桑娘、阎五固定劳作分别 160×232 foot(80,226)、192×232 foot(96,226)，保留原阎五站姿资源；镇街使用专属角色 ID 和姿态，不再套蓝衣染色；两人的位置移到现有晾线与轮架附近，仍是原互动 ID、任务及碰撞机制。固定劳作不作为走路或完整动作循环。

**验证边界**：独立项目副本 Godot 4.8 资源导入无脚本错误；资源注册检查通过（SW 四帧与其他七向精确静立、两角色 NW 攻击/受击、两名居民及原阎五站姿存在）；仅构建隔离槐荫场景校验两居民处于可走地面、无道具/房屋碰撞、安全接近点在 E 范围，两个检查通过。快速退出仍出现已知 4 对象和 2 音频资源占用警告。未自动操作游戏、未做全流程测试或截图、未使用真实存档。需玩家确认实际动感、比例、无遮挡及道具位置。R56 同版不计新轮次，不提升还原评分，R59 复审节奏不变。

## R57 三头身居民与手形光标
禾儿、赵翁、结绳阿榆、鲁师傅、庄七五张独立透明 WebP（160×256）已接入居民 manifest 和对应身份；足点依次 (80,238)、(88,238)、(83,238)、(90,238)、(81,238)。居民实际行走/交谈见 R57 隔离日志。七个 GPT 原创 32×32 透明 PNG 置于 assets/art_han25d/cursors，热点 (6,4)：default_hand、door、inspect、treasure、forbidden 已绑定槐荫/古渡探索；grab_hand、pickup 仅预置，待实际抓取和拾取。古渡暂用复用无格河岸，尚缺专属底图、四车夫、客房及其余人物。无玩家评分变更。

### R57 同版资源整理
历史试跑截图由 docs/screenshots、docs/screenshots_v1 的 README 链至固定历史提交；这两目录及 art_reference 使用 .gdignore 避免把截图、原始切图源误导入引擎。已替换的第一版禾儿、赵翁 SW 候选归历史，不再作为后续风格参考；新图在 huaiyin_hd/residents。保留所有未判定废弃的动态方向/未来动作资源、源图及参考；移除未引用旧 SVG，保留应用图标与战斗石块回退图。
