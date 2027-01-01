# R64 · 战棋援护预判、同名编队、真实见证闲谈与许昌静态人物储备

> **分支与基线**：`feat/r64-combat-party-polish`（基线 `main 2c202bb`，含 R63 PR #31 `b79fefa` 与纯文档叙事口径校准 PR #32 `2c202bb`）。开发署名：Antigravity（Neon XHigh）。关联未完结提案 `#3`、`#4`、`#11`、`#16` 与已拍板行为账合同 `#25`（仅引用，不自动关闭）。本轮不触碰尚未批准的后续城市剧情、三阵营判定与 R63 东巷生活内容。**本次同期完成 [R64 五轮全维复审](ORIGINAL_FIDELITY_PROGRESS.md#r64-全维复审)，维持 45/20/15，不凭测试涨分，待豆导/Muse 独立审查及喵总亲测。**

## 一、本轮实际改动

### 1. 战棋援护共享结算、净资源/净时序预判与空耗拦截
- **共享援护求解**（[timeline_engine.gd](../scripts/combat/timeline_engine.gd)、[battle_scene.gd](../scripts/combat/battle_scene.gd)）：新增 `TimelineEngine.resolve_support()`，统一 12 项友方/自身援护策术与「休息」的预览副本与实际结算顺序（含先付内力再自回、强护阵保留、`wangzuo_ce` 拉条后清缓与 `juding_qiankun` 清缓后拉条先后顺序、时钟下限 `0.0` 截断）。
- **满血纯治疗零空耗**：新增 `_wasted_heal()`，纯治疗技能（如「回春散」）将满血友军排除出 `_can_target()` 合法集合；悬停满血目标显示「气血已满 · 不耗内力与行动」，点击与执行入口二次拦截不扣蓝、不耗回合；复合策术（如「兵贵神速」「清议明心」「举贤定策」）对满血目标仍可施放。
- **净值与禁行反馈对齐**：`_preview_skill()` 保留 `delta_time` 为行动耗时，新增 `net_time` 显示含自拉条后的净计时变化；单人/群体援护按实收上限显示血/内恢复与净内力（仅实际自回蓝时标注「（含回补）」），浮字超长时压缩显示、完整明细写入战报；鼠标划过禁用按钮（剧情战禁撤退、低内力/错兵器招式、满资源药物）时清除旧预测并显示实际禁用原因、释放焦点；移动/撤回焦点不再误显普攻预测；战中道具行直接显示可得回复值；战后 `_learnable_example()` 改用 `SkillTree.is_only_jp_short()`，消除「差 -45 JP」负数边界且不泄露未解锁秘技资格。

### 2. 跨场景调停防重、15/18 在场与队内闲谈边界、真实见证与周伯称呼
- **逐句审核 33 段闲谈**（[party_banter_and_revisits.json](../data/dialogue/party_banter_and_revisits.json)、[party_banter.gd](../scripts/systems/party_banter.gd)）：沿用「不把所有队友功能锁为出战」约定，逐段核定 **15 段现场见闻** 显式加 `requires_presence: true`（须在出战四席），保留 **18 段队内议事/书信/策略与经济被动说明** 为在册可谈（不误删魏/吴三英书信、鲁肃调停与关赵讨论）。
- **真实当日见证与经历**：补齐 `ford_rescue_pending` 记忆（渡口刚解围尚未点齐发车时不提前说五人已回家）；修正 `pair_xunyu_xuchu_register`（`{ford_deed}` 严格区分托辕/亲见议和/听闻议和/并肩作战/无记录泛论）、`trio_huaiyin_wine_oath`（`{xu_huaiyin_intro}` 避免议和或后招许褚仍说「头一回并肩干架」）、`pair_xunyu_guojia_governance` 与 `pair_lusu_xunyu_statesmen`（不再写死单一路线）。
- **跨场景同袍调停唯一回执**（[exploration_scene.gd](../scripts/world/exploration_scene.gd)、[overworld_map.gd](../scripts/world/overworld_map.gd)）：大地图与城内两入口共用 `PartyBanter.resolve_mediation()` / `finish_choice()`，同一话题跨场景、换选项、冷读档共用 `banter_reward_<id>` 只领一次（属性按 99 封顶）；拒绝空 ID、未展示话题、错场景、缺同伴与伪造选项。菜单队伍页「同行闲谈」按实际可谈状态启用，动态显示改键名，标题改为「出战 X/4 · 在册 Y 人」。
- **周伯复命后待命称呼修正**（[huaiyin_town.gd](../scripts/world/huaiyin_town.gd)）：复命后周伯对荀彧、郭嘉、关羽直呼「这位……」的现场指认改为 `GameState.is_in_battle_squad()` 门控；当三人在册但处于待命时保留听闻与在册进度回话，不再对着空处指人。

### 3. 同名角色选择、行囊精准缺口与旧档编队规范
- **行囊服用预览与同名消歧**（[game_state.gd](../scripts/autoload/game_state.gd)、[game_menu_modal.gd](../scripts/ui/game_menu_modal.gd)）：新增只读 `GameState.consumable_preview()` 供菜单与 `use_consumable_on_hero()` 共用，精准报告「气血已满」或「内力已满」而非混报「气血与内力已满」，提交前二次校验库存扣除成功。行囊弹层以「序号 + 领队/出战/待命 + 姓名 + 实得变化」作唯一条目，主角与同伴同名且血内相同时互不覆盖；当主角与在册同伴重名时，角色页顶栏以「领」字与同伴「出」字区分。
- **四席与旧档规范**：`is_in_battle_squad()` 统一通过 `get_battle_squad()` 判定；`from_save_dict()` 清洗 `party_order` 重复项/无效 ID 并补全在册漏项，保证领队先占首席且 `active_squad` 上限 4 席；保留明确单人出战（`["lin_qingyun"]`）不自动补满，缺失 `active_squad` 字段的旧档则按旧顺序补足至多 4 席。无存档 schema 变更。

### 4. 许昌静态人物美术储备接入（周文与崔氏家宰）
- 经人工逐张审视 `.godot/r63/director-art/` 六件候选 WebP 的三头身比例、人物身份（周文褐帽青衫持书简；崔氏家宰深靛衣持田契，非拒收盔甲稿）、真实 SE/SW 非镜像朝向与干净透明通道后，正式接入为许昌静态人物储备（**仅静态储备接入，不宣称许昌全城玩法验收或扩城**）：
  - `assets/art_han25d/chars/bookseller_zhou/idle_{SW,SE}.webp`、`portraits/bookseller_zhou.webp`
  - `assets/art_han25d/chars/cui_steward/idle_{SW,SE}.webp`、`portraits/cui_steward.webp`
  - `assets/art_han25d/manifest.json` 如实登记原生 SE/SW 与 6 个缺失静立方向、全缺失行走/战斗状态（`flip_h=false`、`walk={}`，不伪造八向）。
  - 仅删除 `directional_sprite_2d.gd` 中 `bookseller_zhou` / `cui_steward` 两条 `merchant_chen` 别名；精准替换 `xuchang_bookshop_interior.gd`、`xuchang_main_street.gd`（含 L636 识契分支内联头像）、`city_xuchang.json`（14 处）与 `city_nanyang.json`（7 处）共 21 条周文头像；槐荫 `merchant_chen`（7 处对白与药肆）及南阳古驿老掌柜（2 处）均保持原样不动。

## 二、隔离验证证据（Windows Godot 4.8，Dummy 静音，真实图形）

运行环境：Windows，Godot 4.8 stable (`6b1d9928d`)，OpenGL Compatibility / RTX 2080 SUPER，隐藏窗口、屏外 `-6600,0`、1280×720、`--audio-driver Dummy`、固定 60 帧（R62 按原驱动 30 帧），六项用户/临时目录环境变量全部隔离至项目内 `.godot/r64/`、`.godot/r62/`、`.godot/r63/` 批次目录，**零触碰玩家实际存档**。

| 验证批次与入口 | 实测结果 | 退出码 / stderr | 说明 |
|---|---|---:|---|
| 隔离资源导入 (`--headless --import --quit`) | 生成 6 份新 WebP `.import` 与测试 `.uid`，零报错 | `0` / `0 B` | `.godot/r64/run3/r64-verify/import.log` |
| 全库单测 (`tests/unit_suite.tscn`) | **407 通过 / 0 失败**（保留全部 376 项 R63 旧断言 + 新增 31 项 R64 断言） | `0` / `0 B` | 覆盖援护、空耗拦截、禁用原因、15/18 闲谈与见证、跨场景调停、同名选人、旧档四席、周伯待命、周文/家宰素材 |
| R64 机制契约 (`tests/r64_contract.tscn`) | **`R64 CONTRACT END failures=0`** | `0` / `0 B` | 独立无场景状态机与全 12 项援护技能边界 |
| R64 真实图形 (`tests/e2e_r64_aid.tscn`) | `--aid` **382 项** + `--cold` **14 项** + `--xuchang-art` **31 项** = **427 项通过** | 全 `0` / 全 `0 B` | 标题实改名「许褚」，`capped_full_click=true`、`disabled_hover=true`，战中 15 回合自然实救 +52 血，冷读档与复访零重领；许昌家宰/周文实景、转向与头像实拍通过 |
| R59 回归 (`e2e_r59_portals.tscn`) | `--controls` **121** + `--compat` **95** = **216 项通过** | 全 `0` / 全 `0 B` | 槐荫与许昌/南阳/柴桑既有入口与返回栈 |
| R60 回归 (`e2e_r60_growth.tscn`) | `--spear` **295** + `--reload` **12** + `--saber` **342** + `--peace` **482** + `--resume` **17** = **1,148 项通过** | 全 `0` / 全 `0 B` | 刀/枪实战、议和与冷读对照 |
| R61 回归 (`e2e_r61_life_knowledge.tscn`) | `--zhouwen-only` **37** + `--zhouwen-reload` **39** + `--honest` **439** + `--honest-reload` **59** = **574 项通过** | 全 `0` / 全 `0 B` | 周文/陈货郎隔离冷读（寻英志已渲染新周文头像，陈货郎未变）与生活玩法 |
| R62 回归 (`e2e_r62_adventure.tscn`) | `--bench` **224** + `--resume` **197** + `--lift` **470** + `--home` **62** = **953 项通过** | 全 `0` / 全 `0 B` | 待命/托辕/回镇/家书回归 |
| R63 回归 (`e2e_r63_cargo.tscn`) | `--start` **216** + `--air` **197** + `--air-cold` **27** + `--ship` **84** + `--ship-cold` **27** = **551 项通过** | 全 `0` / 全 `0 B` | 东巷货箱与寻英志检索零退化 |
| **合计** | **单测 407/0 + 契约 0 失败 + 图形 E2E 3,869 项通过**（23 独立进程） | **全 `0` / 全 `0 B`** | 自动测试不替代玩家亲测验收 |

### 刀线对照观察（同版 R60 `--saber` vs R64 `--aid`）
- **R60 `--saber`（许褚留 90 JP 不学回春散）**：野外遇敌避战扣 25 两后 155 两进镇，23 两开战；战斗 6 次截浪刀、4 次虎啸、2 金疮药、1 回气丸、1 待机、1 虎痴裂地，敌方行动 19 次；战后银两 143（回镇 343），主角 Lv.2 血 48（战终 36）/ JP 100，许褚血 188 / 蓝 13 / JP 185。
- **R64 `--aid`（许褚花 80 JP 学回春散）**：180 两进镇，48 两开战；15 次我方行动（7 次截浪刀、3 次虎啸、1 次回春散实回 +52 血、2 金疮药、1 回气丸、1 虎痴裂地）；战后银两 168（回镇 368），主角 Lv.2 血 68 / JP 100，许褚血 188 / 蓝 15 / JP 105。花 80 JP 换一次稳定救急并推迟许褚下一门锤技升级的取舍在实战中已具可感差异，实际数值是否需要微调留待玩家亲测后再议（本轮未改物价与 JP 公式）。

### 实图人工复查清单（均存于本地忽略目录，未提交 Git）
- `.godot/r64/run3/r64-verify/`：`aid_bench.webp`（出战 1/4·在册 2 人，待命时闲谈按钮灰显）、`aid_study-xu.webp`（同名顶栏「许褚·领」与「许褚·出」，许褚独立耗 80 JP 装回春散）、`aid_bag.webp`（回气丸弹层同时清晰列出「1 领队·许褚 内力已满」「2 出战·许褚 内力已满」）、`aid_rest.webp`（休息悬停净计时 +101.7 与剧情战禁撤退灰行）、`aid_low.webp`（低内力灰行精确差值）、`aid_target.webp`（截浪刀淬锋+5 / 破甲3 净计时预览）、`aid_heal.webp`（回春散 1/1 仅亮伤员、实回血 68→120 与施术者内力 41→27）、`aid_victory.webp`（战后分人研习示例无负 JP）。
- `.godot/r64/run4/r64-verify/` & `r61-verify/`：`xuchang-art_cui_street.webp` / `xuchang-art_cui_talk.webp`（崔氏家宰立像接地比例与对话新头像一致）、`xuchang-art_zhou_shop.webp` / `xuchang-art_zhou_talk.webp`（文渊书肆周文立像与对话新头像一致）、`zhouwen-only_01_codex_zhouwen_only.webp`（寻英志周文页自动加载新头像）、`zhouwen-reload_01_huaiyin_shop_interior.webp`（槐荫药肆陈货郎原样保留）。

## 三、推荐玩家试玩路线（供豆导、Muse 与喵总亲测）

1. **同名建档与出战/待命闲谈**：从标题新游将主角起名为「许褚」，出谷进槐荫，在药肆补回气丸、铁铺买刀淬锋，酒肆邀许褚入队。打开队伍页令许褚「待命」，确认顶部显示「出战 1/4 · 在册 2 人」、闲谈按钮灰显且按改键 `T` 不触发也不记已读；再点「出战」，用鼠标点「同行闲谈」触发官道对话。
2. **个人 JP 与同名用药**：切到技能页看顶部「许褚·领」与「许褚·出」，选「许褚·出」花 80 JP 学并装配「回春散」；切到物品页点「回气丸」或「金疮药」，确认弹层按 `1 领队·许褚`、`2 出战·许褚` 分别显示准确缺口与禁用态，右键只收一层不扣药。
3. **古渡实战援护、禁用悬停与净时序**：进古渡开战，右键开指令先滑过「撤退（禁用）」与「休息」看提示与净计时变化；许褚满血时按 9 选「回春散」，点自己确认不扣蓝不耗回合、右键/Esc 逐层退出；待我方受伤后悬停伤员核对实回血量、净内力与下一位行动者，再点击施救。战后复命、酒肆连宿两次（只扣一次钱）、手动存档后重启游戏冷读复访周伯。
4. **多队友待命与跨场景调停（可选高进度档）**：集齐魏三英后令荀彧待命，验证大地图仍可谈司马懿书信并选调停（属性 +2，99 封顶），进槐荫再谈换选其他选项不重复涨属性；复命后分别在荀彧/郭嘉/关羽出战与待命状态下问周伯，核对「这位」与听闻称呼切换。
5. **许昌静态人物抽查**：走官道进许昌朱雀大街看崔氏家宰、进文渊书肆看周文并打开 F1 寻英志确认独立头像；回槐荫药肆确认陈货郎造型与头像未受影响。

## 四、已知风险、未验范围与后续边界

- **声音未实听**：全部自动化使用 `--audio-driver Dummy`，仅证明音频资源与调用路径无报错，BGM 循环接缝、武器出手/命中/受击与援护音效同步必须由真人在有声环境听验。
- **分辨率与真实旧档**：本轮图形实跑在 1280×720 完成，1080p / 1440p 与 Windows 真实 DPI 缩放、中文输入法候选窗及玩家真实旧档副本（需另行授权提供副本）仍待实机复核。
- **美术仍欠项**：周文与崔氏家宰当前仅有 SE/SW 两向静立与头像，仍缺其余 6 向静立、行走与周文翻书手势；槐荫 11 名借脸居民、申叔独立形象、许褚其余 7 向步行及古渡/家书手物接触细部仍列 [MISSING_ART_SPEC.md](../MISSING_ART_SPEC.md)。
- **文档审计分治**：Gemini 叙事文档审计已按独立纯文档 PR 分治（PR #32 `2c202bb` 已单独合入 `main`，后续叙事微调同样独立成纯文档 PR 排期），不混入 R64 改动远期剧情或城池设定。
