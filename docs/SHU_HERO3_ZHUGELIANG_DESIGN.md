# 蜀线第三英杰（张飞）与诸葛亮触发链 · 下一轮开发交付案

> **文档性质**：本案为可直接交付下一轮开发的设计、数值、对白与验收规格书。  
> **资产准入门禁**：截至 2026-12-28，`assets/art_han25d/chars/` 与 `portraits/` **尚无张飞、诸葛亮及新野城池的正式美术资源**。遵循 `AGENTS.md` 与制片人约定：**在正式角色与场景资源到位前，严禁在游戏运行时接入占位张飞或空壳新野城**。

---

## 一、现状核对与定案依据

| 核对项 | 仓库现状 | 本案结论 |
|---|---|---|
| 三阵营归位逻辑（`scripts/autoload/game_state.gd`） | `STRATEGIST_THRESHOLD := 3`；魏线 `["xu_chu", "guojia", "xunyu"]`（3/3 触发司马懿密札）、吴线 `["ganning", "lusu", "lumeng"]`（3/3 触发周瑜琴笺）、蜀线 `["guanyu", "zhaoyun"]`（仅 2/3，暂缺第三人） | 将 `SHU_HERO_IDS` 补全为 `["guanyu", "zhaoyun", "zhangfei"]`，3/3 后自然触发诸葛亮【卧龙隆中竹札】，与魏吴完全对等 |
| 角色矩阵与主线因果（`CHARACTER_ROSTER.md` / `STORY_AND_FACTIONS.md`） | 蜀线主轴为「新野残信与双义失散 → 博望两难 → 江夏救刘备」；星枢三「天玑·义信之铃」与星枢五「玉衡·渡江之誓」均明定需关羽、张飞重逢并赴江夏护主 | 第三英杰定为 **张飞（`zhangfei` · 燕人翼德）**，既补齐蜀线前排控场空缺，又直接承接救刘备的江夏因果 |
| 大世界坐标（`scripts/world/world_registry.gd`） | `planned_xinye`（新野）R41 预留于 `Vector2(5650, 4510)`，在南阳以南、襄阳以北，距南阳南门直线约 35.89 步 | 新野作为张飞初遇与诸葛亮信使落点（待新野正式外立面与街市底图到位后开放，不铺空城） |

> **R41 布局已调整**。南阳南门现为 `(5510, 3370)`。新野仍只预留中心位置，开放时需按真实门址重新实走。见 [R41 实测](TEST_STRATEGY.md#r41-许昌与南阳之间的自由行走)。

> **R40 调整前的核查记录（以下为历史坐标）**：已核对 `overworld_map.gd` 实际步行累计（`moved_dist / WorldRegistry.LOGICAL_STEP_PX`，`LOGICAL_STEP_PX = 32.0`）与 `WorldRegistry.measure_logical_steps` **完全同口径**。按现坐标，`nanyang_main_street`（中心 `5600, 3420` / 南门 `5600, 3495`）至 `planned_xinye`（中心 `5680, 3760`）中心距约 **10.9 逻辑步**、南阳南门至新野中心约 **8.7 逻辑步**（若设北门约仅 **6.7 步**），明显短于 `AGENTS.md` 普通相邻城镇 **30–50 逻辑步**（槐荫↔许昌 37.5、槐荫↔南阳 39.3）及近郊古渡 **25.0 步**。2026-12-28 制片人明确：不做固定城际路径，也不以强制曲径、渡口绕行凑足步数。开放新野前统一评估总图尺度、城池间距与地貌留白，保持历史相对方位；以可自由行走的正常可通行距离达到普通相邻城镇约 30–50 步（960–1600 px），自然近郊可缩短。玩家可自行选方向、抄近路或绕过自然障碍；暗雷按实际移动距离触发。M 总图和探索继续共享同一坐标。当前约 278 px 的直线距离在默认 148 px/s 下仅约 1.9 秒，目标约 6.5–10.8 秒（均不含地形速度修正、战斗与停留）。原版参考：[完整地图](https://www.3dmgame.com/gl/3640209.html)、[原版实况 30:33](https://www.youtube.com/watch?v=NIHUa7jXZk8&t=1833s)；可见连续地形、自由移动、随角色镜头与可进入城池。上述步数/秒数为本项目目标与计算值，非原版逐城实测。此处只更正设计原则，不改变世界坐标。

---

## 二、人物动机与多解招募事件：《新野桥头的假讣闻》

### 2.1 历史动机与事件症结
司天暗脉（陆衡旧脉）在博望截邮受挫后，派伪邮卒潜入荆北**新野**，向沿汉水北上寻兄的张飞递送一封盖有假江夏驿印的「血字讣闻」，谎称「刘备在江夏遇害、关羽不知所踪」，企图激怒张飞独闯江岸伏兵送死，同时趁乱煽动溃兵抢掠新野北渡粮坊。张飞明知前路是死局，仍提丈八蛇矛欲孤身赴死报仇；新野老驿丞与酒肆掌柜劝阻不住。

### 2.2 三条可玩解法（零重复模板，体现既有同伴与非传统胜负）

| 解法分支 | 触发条件 | 过程与历史风味 | 结局标记 `xinye_zhangfei_method` | 一次性奖励（`xinye_zhangfei_oath_reward`） |
|---|---|---|---|---|
| **A. 同伴直证（免战破局）** | ① **关羽在出战阵容**（优先）；或 ② **赵云在出战阵容且持有 `bowang_dispatch_letter`** | ① 关羽当场现身喝止，兄弟重逢一语戳破假讣闻；② 赵云摊开博望截获的暗脉密函比对笔迹与朱印，证实噩耗纯属伪造。张飞大笑掷碗，随队同行。 | `brother_vouch`（关羽） / `bowang_proof`（赵云） | 银 150 两、90 JP、仁+6、智+4（关羽线另记兄弟重逢标记）、【燕人护心葫芦】 |
| **B. 查证拆伪（智仁免战）** | 在新野街市查勘假讣闻驿印（`xinye_fake_obituary`）并向酒肆老驿丞核实江夏真邮期（`xinye_courier_seal_proof`），且 **智 ≥ 16 或 仁 ≥ 16** | 当众指出假讣闻用印缺江夏水驿暗记且日期早于博望战报，劝散被蛊惑的溃兵，张飞虽恼暗脉卑鄙，却佩服主角细心重义。 | `evidence` | 银 150 两、90 JP、智+6、仁+8、【燕人护心葫芦】 |
| **C. 硬接三招 · 醒志切磋（非传统胜负）** | 无前置，直接迎战狂怒张飞（`mode: "xinye_zhangfei_duel"`，允许撤退） | **非斩杀胜负**：棋盘上将张飞气血削至 `≤ 40%` 或稳守撑过 **4 轮敌方行动**不溃，即自动停战触发「醒志收矛」演出——张飞发觉主角招式留手、绝非奸细，酒醒听明真相后大笑结交。 | `duel` | 银 170 两、85 JP、勇+10、仁+4、【燕人护心葫芦】 |

> **结案后回访变化**：新野北渡粮坊重开、溃兵散去；新野酒肆掌柜与老驿丞依 `xinye_zhangfei_method` 给出不同回访台词，不再重复发奖。

---

## 三、张飞固定数值、装备、技能构筑与主角师承

### 3.1 角色定位与基础模板（`data/characters.json`）
- **定位区分**：关羽偏单点破甲爆发与威慑降攻；赵云偏低耗时 2 格机动窃时；许褚偏 1 格单体巨力推条（68/84）。**张飞定位为「2 格蛇矛贯刺 + 范围断喝推条 + 残血抗压狂战」**。
- **模板数值（`party_templates.zhangfei`）**：
  - `id`: `"zhangfei"`，`name`: `"张飞"`，`title`: `"燕人翼德"`，`faction`: `"蜀汉名将"`
  - `level`: `2`，`jp`: `115`
  - `base_stats`: `{"max_hp": 182, "max_mp": 58, "atk": 33, "def": 18, "spd": 98, "move": 3}`
  - `weapon`: `"zhangba_serpent_spear"`，`learned_skills`: `["dangyang_roar", "shemao_pierce", "yanren_paoxiao"]`
  - `equipped_active`: `["dangyang_roar", "shemao_pierce"]`，`equipped_passive`: `"yanren_paoxiao"`
  - `learnable_skills`: `["dangyang_roar_2", "yifu_dangguan", "liejia_strike", "yunbu_step", "passive_ironwall"]`
  - `bio`: `"涿郡燕人，字益德，性烈如火却极重兄长与乡邻情义。手挺丈八蛇矛，怒喝一声可令群敌阵脚大乱。"`

### 3.2 新增道具（`data/items.json`）
| `id` | 名称 | 槽位 | 属性 | 说明 |
|---|---|---|---|---|
| `zhangba_serpent_spear` | 丈八蛇矛 | `weapon`（`owner: "zhangfei"`） | `atk +11, max_hp +10` | 张飞随身镔铁长矛，矛锋曲折如蛇，挑刺势猛（攻击+11，气血上限+10，张飞专用）。 |
| `yanren_wine_gourd` | 燕人护心葫芦 | `accessory` | `max_hp +26, atk +6, def +4` | 张飞于新野赠予同袍的铜包酒葫芦，豪气护心（气血上限+26，攻击+6，防御+4）。 |
| `xinye_fake_obituary` | 伪造江夏血书 | `quest` | — | 潜入新野的假邮卒留下的伪造讣闻，墨迹仓促且缺江夏水驿暗记。 |
| `xinye_courier_seal_proof` | 新野驿簿核印 | `quest` | — | 新野老驿丞抄录的近十日江夏真实邮期，可当场拆穿假讣闻时间破绽。 |
| `zhuge_liang_bamboo_slip` | 卧龙隆中竹札 | `quest` | — | 蜀汉三英齐聚后由隆中童子呈递的青竹密札，指明刘备江夏之危并约赴隆中共议救主。 |

### 3.3 新增技能（`data/skills.json`，全部复用现有战斗效果字段）
| `id` | 名称 | 归属 / 类型 | JP / 前置 | 蓝耗 / 耗时 / 范围 | 威力与 `effect`（零新引擎依赖） |
|---|---|---|---|---|---|
| `dangyang_roar` | 当阳断喝 I | `zhangfei` / `active` | 0 JP | 14 / 122 / `self_aoe` 2 格 | `power_mult: 1.14`, `effect: "stagger_push"`, `effect_value: 44`（周身 2 格群伤并集体推条 +44） |
| `dangyang_roar_2` | 当阳断喝 II | `zhangfei` / `active` | 110 JP / `dangyang_roar`（`replaces`） | 16 / 114 / `self_aoe` 2 格 | `power_mult: 1.30`, `effect: "stagger_push"`, `effect_value: 58`（耗时缩至 114，推条增至 +58） |
| `shemao_pierce` | 蛇矛贯阵 | `zhangfei` / `active` | 0 JP | 12 / 106 / `range: 2` | `power_mult: 1.40`, `effect: "armor_pierce"`, `effect_value: 8`（2 格破甲重刺） |
| `yifu_dangguan` | 一夫当关 | `zhangfei` / `active` | 120 JP / Lv.2 / `dangyang_roar` + `shemao_pierce` | 18 / 126 / `self_aoe` 2 格 | `power_mult: 1.36`, `effect: "weaken_atk"`, `effect_value: 8`（合流技：2 格群伤并大幅降攻 -8） |
| `yanren_paoxiao` | 燕人咆哮 | `zhangfei` / `passive` | 0 JP | 被动槽 | `bonuses: {"atk": 6, "def": 5, "low_hp_bonus": 0.25}`（复用既有低血增伤机制） |
| `mentor_zhangfei_roar` | 断喝震锋 | `lin_qingyun` / `active` | 95 JP / `chuanyun_sword` + `qual_mentor_zhangfei` | 13 / 104 / `range: 2` | `power_mult: 1.32`, `effect: "stagger_push"`, `effect_value: 36`（2 格剑气震退敌序 +36） |

> 同步将 `"mentor_zhangfei_roar"` 加入 `data/characters.json` 中 `lin_qingyun.learnable_skills`（旧档由 `GameState.from_save_dict` 自动合并）。

---

## 四、3/3 触发诸葛亮与未来「救刘备」因果链

### 4.1 军师线索触发机制（与魏司马懿、吴周瑜完全对称）
- **触发条件**：`GameState.get_faction_hero_count("shu") >= GameState.STRATEGIST_THRESHOLD`（即关羽、赵云、张飞 3/3 归位）。
- **触发表现**：
  - `world_flags["zhuge_liang_lead_unlocked"] = true`；
  - 新野街市（`xinye_main_street`，正式城池落地后）出现「隆中青衣童子」（`longzhong_boy`），头顶气泡 `！卧龙隆中竹札`；
  - 对话后设置 `world_flags["zhuge_liang_letter_received"] = true`，一次性发放 `shu_zhuge_liang_lead_letter`（`{"item": "zhuge_liang_bamboo_slip", "wisdom": 4, "jp": 40}`），立即 `save_story_checkpoint()`。
  - **绝不提前入队**：诸葛亮本人保留至后续襄阳/隆中开放时正式登场与入队（与司马懿留邺城、周瑜留建业完全一致）。
- **纪事更新（`game_state.gd` `get_faction_progress()` 与 `game_menu_modal.gd`）**：
  - 3/3 未领竹札：`"诸葛亮【线索已开启】→ 关、赵、张三英归位，可赴新野街市向隆中童子查收竹札"`
  - 已领竹札：`"诸葛亮【已获隆中竹札】→ 约于南道贯通后赴隆中/襄阳共议江夏救刘备之策"`

### 4.2 因果桥接：如何影响未来的「江夏救刘备（星枢五 · 玉衡渡江之誓）」
1. **为何刘备会在江夏遇险**：博望密函（`bowang_dispatch_letter`）与新野假讣闻（`xinye_fake_obituary`）同出司天暗脉之手——陆衡故意先切断关、张、赵与刘备的联络，再在江夏设鸿门宴与水岸伏兵孤立刘备。
2. **前置选择在江夏战与隆中深谈中的真实回响（全部写入 `world_flags` 持久化）**：
   - `xinye_zhangfei_method in ["brother_vouch", "bowang_proof", "evidence"]` 且 `nanyang_guanyu_method == "petition"`：关张均未伤无辜官民，江夏突围战开场触发「桃园双翼」——关羽先手牵制敌先锋、张飞据桥断后使敌军首轮全员推条 +24；
   - `has_item("bowang_dispatch_letter")`：提前识破江夏暗脉伪邮暗哨，解锁「密道救刘备」非强攻分支；
   - `ny_scroll_ending != ""`（R39 宛西《左氏》）：隆中初见诸葛亮时触发额外评语，赞许主角重信守诺、非只凭蛮勇之客。

---

## 五、可直接接入的对白草案（沿用 R36 短句标准，单框 ≤ 75 字）

### 5.1 新野张飞事件（`data/dialogue/hero_zhang_fei_xinye.json` 关键节点）
- **初遇张飞（`zf_intro`）**：
  - 张飞：「闪开！江夏送来血书说俺大哥遭了暗算，二哥也没了音信——老子今日就算拼死在江岸，也要挑翻那帮杂碎！」
  - 主角：「翼德兄且慢！这封血书来历古怪，先前博望坡便有假军邮作祟，万莫中了调虎离山之计！」
- **关羽出战直证（`zf_brother_vouch`）**：
  - 关羽：「三弟休得胡闹！某此刻就立在你眼前，何来『下落不明』之说？分明是宵小伪造讣闻激你送死！」
  - 张飞：「二哥？！哈哈哈哈，俺就说谁能伤着二哥！好险差点叫这纸假书骗去白送性命——这笔账咱们兄弟一块算！」
- **赵云+博望密函直证（`zf_bowang_proof`）**：
  - 赵云：「翼德兄请看这封博望截获的暗脉密函！字迹与江夏假血书如出一辙，正是司天暗脉故意割裂蜀中音讯！」
  - 张飞：「呸，好阴毒的鼠辈！多亏子龙和{player_name}兄弟替俺刹住这一步，否则险些误了大哥大事！」
- **醒志切磋收矛（`zf_duel_wake`）**：
  - 张飞：「住手！你方才两剑明明能直取俺破绽，却只挑矛杆挡架……你不是暗脉派来的刺客！快说，那封血书到底怎么回事？」
- **隆中童子呈递竹札（`zf_zhuge_letter`）**：
  - 隆中童子：「先生算准关、赵、张三位将军终会重聚荆北，特命小童在新野奉上【卧龙隆中竹札】。」
  - 竹札正文：「{player_name}足下：司天暗脉伪邮断信，意在孤立玄德公于江夏。今三英既合，大局已现转机；待南道贯通，请携三英过隆中一叙，共定渡江救主之策。南阳诸葛亮谨启。」

### 5.2 张飞师承事件（写入 `data/dialogue/mentor_events.json` -> `mentors.zhangfei`）
- `qual_id`: `"mentor_zhangfei"`，`skill_id`: `"mentor_zhangfei_roar"`，`skill_name`: `"断喝震锋"`，`virtue_bonus`: `{"courage": 2, "benevolence": 1}`
- `intro_lines`：
  1. 「哈哈，{player_name}兄弟想学俺在桥头吓退敌阵的法子？蛇矛沉重你使不惯，可把丹田一口正气逼进剑风、隔步震乱敌阵的『断喝震锋』，俺倒能教你！」
  2. 「先答俺一句：若大队敌兵堵住渡口、身后全是逃难老幼，前头第一声断喝图的是什么？」
     - 正确（`mentor_pass_zhangfei`）：「【声势护民】不图逞口舌之快，而是借沉雷之势震乱敌军先后、替身后乡亲抢出撤离空当！」
     - 错误（`mentor_fail_zhangfei`）：「嗓门越大越威风，吼完就不管乡亲独自冲杀」
     - 取消（`mentor_cancel`）：「容我先体会翼德兄吐气开声的架势」
- `fail_hint`：「张飞瞪眼摆手：『光顾着自己喊痛快，身后乡亲谁护着？再想想断喝护民的理儿！』」
- `pass_line`：「张飞拍掌大笑：『痛快！正是替乡亲抢出活路！这式「断喝震锋」的运气法门授你了，快去「技能 → 技能研习」参悟罢！』」

---

## 六、前置正式素材清单与下一轮验收清单

### 6.1 必须到位后才可开工实装的正式资产（已同步登记 `MISSING_ART_SPEC.md` 与 `ASSET_TRACKER.md`）
1. **张飞正式角色资产**：`@han_25d_town` 独立 8 向静立 + 同身份头像（燕颔虎须、黑甲红缨、**固定单侧持丈八蛇矛，严禁换手与镜像**）。
2. **新野城池正式资产**：大世界 `xinye_exterior` 外立面 + `xinye_main_street` 无网格底图 + 2–3 栋新野特征建筑（县衙/北渡粮坊/招贤酒肆，避免简单调色复用南阳）。
3. **非阻塞复用/远期项**：隆中青衣童子与新野老驿丞初期可透明复用既有正式 NPC 候选（在 `ASSET_TRACKER.md` 标注）；诸葛亮 8 向静立与头像留待隆中/襄阳开放轮次补齐。

### 6.2 下一轮实装验收清单（隔离副本 + 无头逻辑 + 图形抽查）
- [ ] **状态与三阵营校验**：`SHU_HERO_IDS` 更新为 3 人；旧档升级载入后自动合并 `lin_qingyun.learnable_skills` 中的 `mentor_zhangfei_roar`，既有 2/3 蜀线存档不崩溃、不提前触发诸葛亮竹札。
- [ ] **三条解法与非传统胜负**：隔离专项 `e2e_round40.tscn`（`--headless --audio-driver Dummy`，独立档 `r40_<pid>`）分别验证：关羽出战免战、赵云+博望密函免战、查证智仁免战、以及「醒志切磋」达到血量 ≤ 40% 或 4 轮停战收矛。
- [ ] **技能与师承闭环**：张飞 115 JP 研习「当阳断喝 II」自动替换 I 阶、`yanren_paoxiao` 低血增伤生效；主角通过张飞师承考验解锁 `qual_mentor_zhangfei`，耗 95 JP 习得并装配「断喝震锋」。
- [ ] **3/3 诸葛亮竹札与持久化**：凑齐关、赵、张后隆中童子现身，领取【卧龙隆中竹札】（+40 JP、智+4），自动档冷重载不重复发奖且 `J → 纪事` 与 `游戏标题 → 继续游历` 状态一致。
- [ ] **1280×720 图形抽查**：核验张飞 8 向朝向与丈八蛇矛持手一致性、新野大世界城门对齐（`gate_error = 0`）及城内行走/碰撞/Y-sort。
