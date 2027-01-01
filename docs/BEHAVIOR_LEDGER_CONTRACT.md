# 行为账统一实现合同（Behavior Ledger v1）

## R63 东巷的亲见范围

`huaiyin.cargo.*` 归 `cargo`，发生于 `huaiyin_town`，仅用原账去重，无传播频道、专用存档或好感分。读箱、问价、取消和回访不写行为。交易由原 TradeSystem 结算。

| 后缀 | 事实与见证 | 后续 |
|---|---|---|
| lesson | 在粮棚跟阿榆试手，只有 rope | 可在绳盘直接卸力，不单独触发委托 |
| jammed | 复命后硬拉失手，庄七和申叔在场 | 留下失策，可按箱盖或用手艺恢复 |
| braced | 在箱沿垫木或用阿榆教的手法，庄七和申叔见证 | 桩脚收尾，读档后可续 |
| vented / lashed | 两位在场者 porter、ferryman 见证，互斥 | 留箱拆卖或赶船收货。旧账 sloppy 仅限庄七暂停拆卖，mended 恢复。阿榆、何定和队友不自动得知 |

## R62 古渡补充

东、西两端实际处理后由禾儿清点，沿用 `huaiyin.ford_rescue.all_counted`。摘要区分扶坐或夹板、合力托辕或抵轮。许褚仅在参与托辕且清点时仍随队才列入该条见证。未齐便托人收尾仍记 `huaiyin.ford_rescue.delegated`，已照看满仓时保留照看事实。周伯和磨坊回话不能把照看过的人再说成自行负伤跛回。

临时状态 `ford_wheel_seen`、`ford_chock_taken`、`ford_oar`、`ford_brace` 归原 world_flags，旧档缺键视为未开始该步。错试不写结果，发车时清理。沿用原结算与知情传播范围，家书、五碗和读档刷新均不另发奖励。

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
| `huaiyin.perilla_seed.verified` | `seed` | `positive` | `seeds`, `apprentice`, `weigher` | `huaiyin_market` | 获 16 两净利 10 两（若先诚信交药则本金减至 4 两）；兰姑认可辨药眼力 |
| `huaiyin.axle_wedge.crafted` | `axle` | `positive` | `axle`, `forge_master`, `xu_chu` | `huaiyin_cart_shed`, `huaiyin_forge_interior` | 一次性获 25 JP 并留五道刻痕，小石与鲁师傅回访留记 |

## 4.1 槐荫镇生活与关系扩充事件表（R61）

新增生活事件沿用同一 `BehaviorLedger` 接口与防全知频道约束（补齐 `writer`、`loom`、`rope`、`wash` 所属街区频道），不新建平行好感或声望条：

| 事件 ID | 关联任务 | 极性 | 见证者 | 传播范围 | 实际回访／职业后果 |
|---|---|---|---|---|---|
| `huaiyin.herb_weigh.honest` | `herb_weigh` | `positive` | `weigher` (+ `apprentice` 若验货) | `huaiyin_market`, `huaiyin_shop_interior` | 实秤付 24/36 两（满秤赠云谷草药散 ×1）；荆嫂紫苏子熟客价 6→4 两；百工药肆兰姑开放一次 15 两代煎云谷草药散；陈货郎赞许；东门/铁铺/酒肆不知情 |
| `huaiyin.herb_weigh.cheated` | `herb_weigh` | `negative` | `weigher`, `herbalist` | `huaiyin_market`, `huaiyin_shop_interior` | 蒙混得 18 两但被兰姑退货；罗婆婆拒再收药、荆嫂冷淡无熟客价、兰姑拒代煎、陈货郎叹息；可赔还 18 两补救但原失策留账 |
| `huaiyin.herb_weigh.atoned` | `herb_weigh` | `mixed` | `weigher` | `huaiyin_market`, `huaiyin_shop_interior` | 自赔 18 两致歉缓和罗婆婆与荆嫂态度，仍保留 `cheated` 历史且不开放兰姑代煎 |
| `huaiyin.ledger_audit.verified` | `ledger_audit` | `positive` | `writer`, `porter`, `mill`, `axle` | `huaiyin_east_road`, `huaiyin_grain_depot`, `huaiyin_cart_shed` | 核去虚船钱 6 两与串行换轴 10 两，得 20 两并将四城实价写入行商志；赵翁、庄七、满斗、阎五四人回访致谢；酒肆/陶院/药肆/东门/西门不知情 |
| `huaiyin.ledger_audit.sloppy` | `ledger_audit` | `negative` | `writer`, `porter`, `mill` | `huaiyin_east_road`, `huaiyin_grain_depot` | 草率勾销令庄七与满斗背上错账埋怨，庄七拒透商情行情，满斗不再轻信代核；可自出 6 两补平致歉 |
| `huaiyin.ledger_audit.mended` | `ledger_audit` | `mixed` | `writer`, `porter` | `huaiyin_east_road`, `huaiyin_grain_depot` | 自出 6 两补平错账恢复庄七商情问答，原 `sloppy` 记录保留于行迹账 |

## 4.2 许昌首个街区事件表（R65 · 「炉火不等人」）

许昌新增事件严格沿用 `BehaviorLedger` v1 合同与防全知频道约束，不另开平行声望条；未参与时零记录、零惩罚。新增许昌频道：`xuchang_smithy`（老邢、炭脚赵三、阿满）、`xuchang_yamen_outer`（程简）、`xuchang_south_tea`（阿满）、`xuchang_south_gate`（南门军吏）、`xuchang_avenue`（南门军吏、许昌驿使）、`xuchang_bookshop`（周文，始终隔离于炉火纠纷）。

| 事件 ID | 关联任务 | 极性 | 见证者 | 传播范围 | 实际回访／职业后果 |
|---|---|---|---|---|---|
| `xuchang.forge_queue.charcoal_checked` | `xuchang_forge` | `positive` | `xuchang_charcoal_hauler` | `xuchang_smithy` | 侧巷实地敲辨揪出半筐潮碎末，炭车实价由 60 降至 45 两并解锁工序台调序 |
| `xuchang.forge_queue.voucher_stamped` | `xuchang_forge` | `neutral` | `xuchang_clerk_cheng` | `xuchang_yamen_outer` | 呈交用炭明细由程简核印《军械炭料拨付令》（仅保军械单） |
| `xuchang.forge_queue.plan_reordered` | `xuchang_forge` | `positive` | `xuchang_smith_xing` | `xuchang_smithy` | 在百工甲兵铺工序台排定「旺火锻刃、余火淬犁」火候工序 |
| `xuchang.forge_queue.charcoal_paid` | `xuchang_forge` | `mixed` | `xuchang_smith_xing`, `xuchang_charcoal_hauler` | `xuchang_smithy`, `xuchang_yamen_outer` | 实付 45/60 两现结炭车，双单准期交付并获老邢留炉期（正价 25 两优先官炉精淬，非折扣）；程简记私垫绕批文；周文与南门不知情 |
| `xuchang.forge_queue.reordered` | `xuchang_forge` | `positive` | `xuchang_smith_xing`, `xuchang_charcoal_hauler`, `xuchang_farmer_aman` | `xuchang_smithy`, `xuchang_yamen_outer`, `xuchang_south_tea` | 验炭改序贴补 15 两炭差夜工，双单合规销号并获留炉期，排期牌双绿、阿满准期领犁；周文与南门不知情 |
| `xuchang.forge_queue.army_first` | `xuchang_forge` | `mixed` | `xuchang_smith_xing`, `xuchang_clerk_cheng` | `xuchang_smithy`, `xuchang_yamen_outer`, `xuchang_south_tea` | 凭批文先交军械，领助办工钱 30 两，无优先炉期；阿满犁铧展期半月误农时 |
| `xuchang.forge_queue.tools_first` | `xuchang_forge` | `negative` | `xuchang_smith_xing`, `xuchang_farmer_aman` | `xuchang_smithy`, `xuchang_yamen_outer`, `xuchang_south_tea`, `xuchang_avenue` | 先赶春耕犁铧保农时，军械晚交一日致朱雀大街布告栏张贴《申饬通报》并拟罚 30 两；南门军吏与驿使见榜知情，文渊书肆周文仍不知情 |
| `xuchang.forge_queue.fine_borne` | `xuchang_forge` | `mixed` | `xuchang_clerk_cheng` | `xuchang_yamen_outer`, `xuchang_smithy` | 代缴 30 两或凭许昌结案实绩（不凭仁德数值）陈情减半缴 15 两销符，原 `tools_first` 申饬案底保留不抹 |

## 5. 十案远期对接提示（未实施新城）

后续关羽（#5）、张飞（#6）、赵云（#7）、黄忠（#8）、马超（#9）、贾诩（#19）、司马懿（#20）、周瑜（#21）、蔡文姬（#22）、甘宁（#23）直接复用同一 `BehaviorLedger.record()` 与 `npc_knows()` 接口，不另建独立好感条。
