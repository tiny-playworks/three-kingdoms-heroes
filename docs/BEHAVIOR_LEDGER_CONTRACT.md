# 行为账统一实现合同（Behavior Ledger v1）

> 依据 GitHub Issue #25（2026-12-31 豆导提案 + 豆包补充 + 喵总批准）落地，率先在槐荫镇「陶院双印」「古渡辨绳／议和／强攻」与街坊职业互动中验证。

## 1. 存储与旧档兼容

- 持久化载体：复用 `GameState.world_flags["behavior_ledger"]`，随自动档与三个手动档自动读写，不新建平行存档系统或重建任务引擎。
- 旧档安全：缺少 `behavior_ledger` 键的旧存档读取视为空账（`all_entries() == []`），**严禁伪造玩家未做过的行为**。
- 实现脚本：[behavior_ledger.gd](../scripts/systems/behavior_ledger.gd)。

## 2. 数据字段与命名规范

事件稳定 ID 统一采用 `<region>.<event>.<outcome>`（可重复且有真实差异的事件另附 `instance_id` 生成 `<base>#<instance_id>`），按 `event_id` 去重，重复点击、重进场或读档绝不重复记账或重复发奖。

| 字段 | 类型 | 说明 |
|---|---|---|
| `event_id` | `String` | 稳定唯一键，如 `huaiyin.potter_stamp.shared_silver` |
| `quest_id` | `String` | 关联的日志任务键（如 `stamp`、`snare`、`grain`） |
| `actor` | `String` | 主要当事人物或对象 ID |
| `place` | `String` | 发生场景 ID |
| `outcome` | `String` | 结果态标签 |
| `polarity` | `String` | `positive` / `negative` / `mixed` / `neutral`（负面与失策同账） |
| `cost` | `String` | 实际付出的银两、物品、机会或信任代价 |
| `witnesses` | `Array[String]` | 在场亲见的人物 ID |
| `spread` | `Array[String]` | 事后可合理知情的传播范围频道（禁止全城全知） |
| `summary` | `String` | 玩家可在日志中看到的真实记述，不剧透未来公式 |
| `feedback_ref` | `String` | 可见反馈锚点（日志、回访、商铺或工位变化） |
| `seq` | `int` | 严格递增的发生顺序 |

## 3. 智／仁／勇边界与知情传播规则

1. **智／仁／勇不替代个人证据**：全局德行保持在 `GameState`（0–99），只由有明确代价或担当的事件推动，绝不通过重复闲谈刷分；陶院说情必须凭「给阿梨留座」这一真实行为证据，不以仁数值跳过。
2. **禁止全知**：NPC 引用某条行为记录必须通过 `BehaviorLedger.npc_knows(npc_id, event_id)`，仅当该 NPC 位于 `witnesses` 或其频道与 `spread` 有交集时才可知情；事件发生后随复命等合理途径才调用 `propagate()` 扩大传播范围。
3. **负面行为同账**：封窑独印、斩长绳响铃、木签冲走、未亲手清点伤员先行离渡等负面／代价行为均写入同一账本并留下可见回访后果，同时不硬锁主线。

## 4. 槐荫镇试点事件表（R59）

| 事件 ID | 关联任务 | 极性 | 见证者 | 初始传播范围 | 实际回访／职业后果 |
|---|---|---|---|---|---|
| `huaiyin.potter_seat.placed` | `seat` | `positive` | `potter_daughter`, `potter` | `huaiyin_potter_yard`, `huaiyin_potter_house` | 正屋留座证据，可凭真实人情说服缪伯免 12 两 |
| `huaiyin.potter_stamp.shared_silver` | `stamp` | `positive` | `potter`, `potter_daughter` | `huaiyin_west_alley`, `huaiyin_potter_yard`, `huaiyin_shop_interior` | 开放修坯案封药；兰姑复用小满瓷罐，补药每味减 5 两；阿绫可闻 |
| `huaiyin.potter_stamp.shared_favor` | `stamp` | `positive` | `potter`, `potter_daughter` | `huaiyin_west_alley`, `huaiyin_potter_yard`, `huaiyin_shop_interior` | 同上，且以留座人情免去 12 两柴钱 |
| `huaiyin.potter_stamp.single_sealed` | `stamp` | `negative` | `potter`, `potter_daughter` | `huaiyin_west_alley`, `huaiyin_potter_yard` | 封窑失封药工位；无药肆瓷罐优惠；西巷阿绫听闻小满静默刮泥 |
| `huaiyin.ford_snare.bell_quiet` | `snare` | `positive` | `xu_chu`(在阵), `cartman_alu`(已低语) | `gudu_ford` | 开启树后议和路径 |
| `huaiyin.ford_snare.bell_rang` | `snare` | `negative` | `tiezhua_xiong`, `xu_chu`(在阵) | `gudu_ford` | 关闭议和，转为强攻或整备 |
| `huaiyin.ford_resolution.peace` | `snare` | `mixed` | `heer`, `tiezhua_xiong`, `liu_erniang`, `xu_chu`(在阵) | `gudu_ford`, `huaiyin_tavern`（复命后扩至 `huaiyin_grain_depot`, `huaiyin_east_gate`） | 交陈年药酒换五人无伤脱险，无战利/经验/JP；二娘收空坛回赠茶药并减宿费至 10 两；何定与申叔按实情回访 |
| `huaiyin.ford_resolution.battle` | `grain` | `positive` | `heer`, 四车夫, `xu_chu`(参战) | `gudu_ford`, `huaiyin_grain_depot`, `huaiyin_east_gate` | 正常战利与成长；何定、申叔与满斗按实情回访 |
| `huaiyin.ford_tags.saved` / `lost` | `tags` | `positive` / `negative` | `elder_zhou`, `heer`, `mill` | `huaiyin_grain_depot` | 销账或周伯亲自作证，写入日志与回访 |
| `huaiyin.ford_rescue.all_counted` / `delegated` | `grain` | `positive` / `negative` | `heer` (+ 四车夫) | `gudu_ford`, `huaiyin_grain_depot` | 亲点全员 vs 托付先走，周伯与满斗回访区分满仓脚伤后续 |
| `huaiyin.borrowed_bowl.<route>` | `well` | `positive` | `merchant_chen` (+ `xu_chu`) | `huaiyin_well`, `huaiyin_shop_interior`, `huaiyin_tavern` | 熬粥免宿 / 药散 25 两 / 脚夫避敌 12 步 |
| `huaiyin.perilla_seed.verified` | `seed` | `positive` | `seeds`, `apprentice`, `weigher` | `huaiyin_market` | 获 16 两净利 10 两；百工药肆兰姑认可辨药眼力 |
| `huaiyin.axle_wedge.crafted` | `axle` | `positive` | `axle`, `forge_master`, `xu_chu` | `huaiyin_cart_shed`, `huaiyin_forge_interior` | 一次性获 25 JP 并留五道刻痕，小石与鲁师傅回访留记 |

## 5. 十案远期对接提示（未实施新城）

后续关羽（#5）、张飞（#6）、赵云（#7）、黄忠（#8）、马超（#9）、贾诩（#19）、司马懿（#20）、周瑜（#21）、蔡文姬（#22）、甘宁（#23）直接复用同一 `BehaviorLedger.record()` 与 `npc_knows()` 接口，不另建独立好感条。
