# R70 最终实现与验收记录：槐荫—许昌城际步行（#43）＋ 战斗实音与出手反馈（#44）

分支 `feat/huaiyin-xuchang-travel-audio`，基线 `f7b39ad`。设计：Claude Opus；实施与实测：Gemini Neon High。本轮两项 Issue 合并提交一个 PR（`Refs #43 #44`）；**待喵总实机走通并戴耳机实听后方可合并/关闭**。

## 1. #43 槐荫—许昌城际步行（实测最终状态）

### 1.1 两条真实地貌分区与实测取舍
道路不设硬锁、不画黄色城际连线，风险与脚感由地貌区域决定（`WorldRegistry.HUAIXU_ZONES` + `get_terrain_at`），玩家可在两区之间自由斜穿：

| 路线 | 区域 ID | 实测步数（真实鼠标点击进出两城门） | 移速 / 脚步面 | 危险与掉落 | 200 次固定种子遭遇统计 |
|---|---|---|---|---|---|
| **槐岗野径**（直北近道） | `huaixu_ridge` | 北行 **29.56 步** / 南返 **28.40 步**（双向差 1.16 步） | 0.90x / `dirt` | Tier 2（推荐 Lv.2–3），`base_chance 0.072`，`ramp_after 8`，`cooldown 14`；银两 54，48% 掉草药/烟雾弹 | **187 次**（侦察后降至 **121 次**，降幅 **35.3%**） |
| **许槐官道**（东绕官道） | `huaixu_guandao` | 北行 **46.38 步** / 南返 **46.95 步**（双向差 0.57 步） | 1.05x / `dirt` | Tier 1（推荐 Lv.1–2），`base_chance 0.011`，`ramp_after 36`，`cooldown 24`；巡骑常过，偶遇一阶散匪 | **55 次**（野径约为官道 **3.40 倍**） |

- **经济与步数取舍（供 #3 参考，本轮未调价）**：走官道比野径多约 17 步，更接近 `TradeSystem.on_world_travel_steps` 补货周期，且中途十里驿亭可花 15 两随时回满气血内力；走野径省约 17 步并有更高银两与烟雾弹掉落机会，但需承担约 3.4 倍遭遇密度与二阶伏兵风险。
- **避战与撤退**：保留全部五项遭遇处置（迎战/烟雾弹 28 步冷却/轻身绕行/侠威喝退/留财 25 两），战中撤退通过 `EncounterSystem.snapshot_return_point` 准确返回大地图原坐标与朝向。

### 1.2 地标、非战斗选择与出发前路况
- **可辨识地标**（复用已验收 Han25D 道具，单独存入 `_poi_obstacle_polygons`，保持 R68 原有 120 个碰撞多边形零变动）：
  - 官道：岔口路标 `(7005, 3330)`、**十里驿亭** `(7195, 3105)`（可交互）、许槐里程石 `(7010, 2705)`（非交互，与残星碑区分）。
  - 野径：**槐岗塌坡** `(6685, 3010)`（可交互，翻车货郎与碎石坡）、土坡过渡细节 `(6740, 3230)` / `(6660, 2830)`。
  - M 总图：仅新增两个小字标「十里驿亭」`(7330, 3175)` 与「槐岗野径」`(6550, 2940)`，已实图确认与「豫州」字标无重叠、无连线。
- **两处非战斗选择（均有明确代价、无免费涨属性、无重复领取）**：
  1. **十里驿亭**（可重复有偿服务）：付 15 两全队满血满内（银两不足拒绝赊账）；另可询问结合当前均级、冷却与野径状态的实时路报。
  2. **槐岗塌坡·翻车货郎**（一次性 `claim_reward_once("huaixu_ridge_peddler", {})`）：
     - 赠 1 包金疮药救伤 → `world_flags.huaixu_ridge_peddler = "scouted"`，获野径暗哨避险图，长久使 `huaixu_ridge` 遇敌率 ×0.42（实测 200 次穿越下降 35.3%）；
     - 付 20 两请随行**无伤脚夫**引路绕哨（货郎负伤留坡候救，逻辑合理）→ `guided`，本次获 28 步冷却；
     - 自顾赶路 → `ignored`，货车离去，回访留车辙旁白；
     - 暂缓决定 → 不锁定事件。
- **出发前路况情报**：槐荫镇驿卒阿顺新增「打听北往许昌的两条路况」与镇口路牌更新；许昌朱雀大街官府布告栏追加「南道驿况」公告、南门军吏新增「打听出南门往槐荫镇的路况」。文案与实测步数/风险及当前队伍均级一致，不发奖励。
- **中途存读档**：复用现有存档字段（`overworld_pos`、`player_dir`、`encounter_cooldown`、`world_flags`、`claimed_rewards`），不改存档格式；冷启动读档后位置误差 0.00px、状态与一次性防重完整保留。已知：`EncounterSystem._accum_px/_post_cd_steps` 不入档，读档归零。

## 2. #44 战斗实音、出手反馈与克制声场（实听与最终实现）

### 2.1 现有资产实听结论
完整盘点已写入 `docs/screenshots/r70_audio/LISTENING_SHEET.md`（gitignored）：保留三首已获认可的 Lyria 4 原创 BGM，保留弓（`bow_release`/`arrow_impact`）、刀（`blade`/`saber_impact`）、剑挥击（`sword_swish`）、枪挥击（`spear_thrust`）、锤重击（`heavy`）及既有 CC0 脚步/人声/门声。

### 2.2 真实事件驱动的战斗分层音效（无固定延迟假冒命中）
- **单位武器解析**：`AudioManager.weapon_family_for_unit(unit)` 优先读我方装备，其次读 `data/characters.json` 中补全的 23 个敌方模板 `weapon_family` 与 `shielded`（仅 `shield_bandit`/`cui_shield_guard` 标注 `shielded: true`），不再把敌兵误判为剑。
- **六兵器独立映射**：
  - 挥击（`play_weapon_release`，绑真实 swing tween / 放箭帧）：刀 `blade`、剑 `sword_swish`、枪 `spear_thrust`、锤 **`hammer_swing`**、杖 **`staff_swing`**、弓 `bow_release`。
  - 接触（`play_weapon_impact`，绑 `_resolve_strike` 真实结算之后）：刀 `saber_impact`、剑 **`sword_cut`**、枪 **`spear_pierce`**、锤 `heavy`、杖 **`staff_knock`**、弓 `arrow_impact`。
- **真实结果层**（`play_strike_outcome`，一拍一次、严格顺序 `release -> impact (+shield_contact) -> body_hurt -> ward_chime -> ko_fall`）：
  - **盾甲接触（非假格挡）**：物理命中 `shielded` 敌兵时，正常结算伤害并叠加 `shield_contact`（木皮盾面闷响）＋ `body_hurt`，绝不误导玩家以为零伤格挡。
  - **真实减益免疫**：仅当 `_apply_strike_hit` 确认 `debuff_warded == true`（如荀彧「清议明辨」真正化解缓行/降攻）才播 `ward_chime`；普通无减益攻击绝不误触发。
  - **受击与击破**：真实受击播 `body_hurt_1/2`（-15 dB，每 90ms 最多 2 路），击破归零播 `ko_fall`（每 120ms 最多 1 路）；空放/无目标零接触音。
  - SFX 声道池扩至 12 路（4 路步声/UI，8 路专用战斗声道），避免 AoE 吞音。

### 2.3 克制声场与平滑过渡（不增新曲）
- 新增 `AudioManager.set_soundscape(ctx, bgm_key)`，双 BGM + 双环境播放器做 **0.8s 交叉淡入淡出**；同一首 BGM 过门（如街面 ↔ 室内 ↔ 野外）只平滑调音量、不中断重播：
  - `street`（槐荫/许昌街面）：`town_bgm` -12 dB + `amb_street` -16 dB
  - `interior`（两城室内/书肆/铁匠铺/客房）：同曲压低至 -19 dB + `amb_room` -16 dB
  - `field`（大地图/古渡）：`town_bgm` -17 dB + `amb_field` -13 dB
  - `tavern`（醉月酒肆）：`tavern_bgm` -12 dB + `amb_room` -19 dB
  - `battle`（战场）：`battle_bgm` -10 dB，环境层静默

### 2.4 原创音频来源与实录证据
- 13 个新增 `.wav` 全部由 `tools/generate_r70_audio.mjs` 确定性本地合成（CC0-1.0 / 项目原创，零版权风险、零收费 API），完整 sha256 与来源已登记 `assets/audio/foley/SOURCES.json`。
- **有声实录（非 Dummy）**：使用 Godot Movie Maker 真实混音输出 `docs/screenshots/r70_audio/r70_audio_showcase.avi`（1036 帧 @ 30fps，34.53s）与同步提取音频 `docs/screenshots/r70_audio/r70_audio_showcase.wav`（48kHz 立体声 16-bit PCM，峰值 `-5.4 dBFS` 无削波，RMS `-29.8 dBFS`），涵盖全部 6 种兵器、盾甲接触、清议明辨化解、击破倒地及 6 段声场过渡。实听首版后将环境层下调 8–10 dB 重录复听，确认不与压低后的 BGM 争抢。

## 3. 验证结果（独立隔离目录，零触碰玩家存档）

| 测试项 | 命令 / 场景 | 结果 |
|---|---|---|
| #43 步行 E2E（T1–T8，真实图形） | `tests/e2e_r70_travel.tscn` | **44 PASSED, 0 FAILED** |
| #44 音效事件与声场（A1–A5） | `tests/r70_audio_events.tscn` | **27 PASSED, 0 FAILED** |
| 有声实录（R1，非静音） | `tests/r70_audio_demo.tscn --write-movie` | **EXIT 0，34.53s，peak -5.4 dBFS** |
| 全库单元测试基线 | `tests/run_unit_tests.gd` | **616 PASSED, 0 FAILED** |
| R68 大地图碰撞回归 | `tests/e2e_r68_overworld.tscn` | **PASS（120 碰撞多边形未变）** |

## 4. 缺素材 Brief（供豆导 / 制片人后续安排，不阻塞本轮验收）
1. **十里驿亭专用斜视亭棚精灵**（美术）：东汉官道简朴木构四柱草顶/青瓦歇脚亭（可带拴马桩与茶旗），透明底 WebP，约 512×512，斜视光向同 `overworld_abandoned_pavilion.webp`；目前以 `grain_cart` + `courier_signpost` 组合替代。
2. **实录街市/野外环境 Foley**（音频，可选升级）：15–20s 无缝循环真实录制环境音——① 轻风过草与稀疏蝉鸣（替换 `amb_field.wav`）；② 远距集镇微弱车马木器与极克制市井空气感（替换 `amb_street.wav`，不出现清晰人语）。许可须为 CC0 或原创可再分发。

## 5. 遗留与玩家验收路线
- **已知遗留**：环境层挂在 `Score` 总线下随音乐滑块联动（后续可拆独立环境音量条）；`EncounterSystem._accum_px/_post_cd_steps` 读档归零；`e2e_r59_portals` 在 headless 模式下需完整图形视口（本轮改动未涉及 R59 门户逻辑）；实时手操录屏请喵总实机体验时并行确认。
- **建议玩家验收路线**：槐荫镇找驿卒阿顺打听北路 → 先走东边许槐官道经十里驿亭歇脚入许昌 → 看许昌布告栏与南门军吏南道路况 → 走直南槐岗野径遇塌坡货郎做取舍、触发并撤退/避战一场遭遇、中途存读档 → 戴耳机打一场包含刀/剑/枪/锤/杖/弓、盾匪及荀彧在场的战斗，并进出槐荫/许昌街面与室内听声场过渡。
