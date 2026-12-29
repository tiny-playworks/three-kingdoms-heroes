# 结构化事件与对白数据规范（`data/dialogue/`）

> 目标：将人物篇、城市篇、主线与支线对白全部沉淀为**结构化、可直接接入 Godot 引擎的 JSON 事件数据**，支持 `{player_name}` 动态替换、智/仁/勇与队伍构成条件分支、一次性领奖防重锁，确保文本密度与人物质感扎实丰满，而非干瘪表格。

## 目录组织规范
- `data/dialogue/prologue_cloud_valley.json` — **主线·序章篇**：云谷观星台苏醒、三隐士立场交锋、演武坪教学、出谷与首枚星枢复盘。
- `data/dialogue/hero_xu_chu_huaiyin.json` — **R26 槐荫护粮记**。DataRegistry 加载周伯委托、阿婆调查、许褚双路线、凯旋复命与战后补邀。场景负责条件和结算，`huaiyin_lines` 返回副本并按 `cart_replies` 替换对白，`huaiyin_virtues` 读取委托和招募的德行变化。末尾 `xuchu_teammate_interactions_preview` 仅为提案。

### 护粮调查与旧档

| 阿婆处的决定 | 保存到 world_flags.huaiyin_cart | 后续 |
|---|---|---|
| 出 30 两开灶 | pot | 得云谷草药散两包，古渡捎话，回镇听阿婆和二娘说起粥锅 |
| 打听车队暗号 | knock | 两短一长令古渡盾匪惊疑，速度降低 18%，回访听禾儿叩门 |
| 暂不调查 | 无 | 可继续问话或直接出战 |

两种调查共用原有 `comfort_refugee` 一次性标记，独立于智取或强攻。旧档有标记却无调查值时不猜测选择，保留原结算，回访使用通用对白。未招募许褚也可取胜，之后在酒肆补邀，保留任务阶段与战利品。回谷仍沿用 `cv_debrief_1_done`。

R48 复命先读 `gudu_roll_call`。许褚未入队时读 `alone` 提示酒肆。已入队且 `world_flags.gudu_xu_fought` 为真才读 `xuchu_post_victory_banter`，待命、战后补邀或缺少记录的旧档读 `xuchu_at_home`。周伯的 `thanks` 和谢礼明细只在首次领取 `zhou_victory_reward` 时追加。

R55 [缪家留座](../../scripts/world/huaiyin_potter_house.gd)沿用 `world_flags.huaiyin_potter_guest` 的空值、`noticed`、`invited`、`table`、`mat`。选“再看看别处”不改变进度。战前摆碗等护粮成功，战后才摆则同次存入 `huaiyin_potter_waiting`。从正屋回院仍是等客，再从西巷进院才清标记并在压入返回点后写剧情自动档。加载场景本身不推进。旧档缺等待标记时保留原来座位与护粮结果，不补发奖励。父女回话、泥珠去处、碗中陈设共用同一判断。

- 后续扩展命名规范：
  - 人物篇：`hero_<char_id>.json`（含初遇困境、双解法、归位对话、正式入队、队伍联动彩蛋、闲谈）
  - 城市篇：`city_<city_id>.json`（含本地商铺、民生支线、传闻更新、隐藏调查点）
  - 主线/阵营篇：`main_<faction_or_pivot>.json`

## 字段约定
- `event_id`：全局唯一事件键。
- `conditions`：触发前置（如 `quest_stage`、`has_hero`、`min_virtues`、`missing_flag`）。
- `lines`：对白数组；`speaker` 为 `"{player_name}"` 时自动渲染为玩家自定义姓名；`text` 内所有 `{player_name}` 经 `GameState.format_text()` 替换。
- `choices`：分支选项，支持 `style`（`jade` 智/仁倾向、`crimson` 勇/战倾向）、`virtue_delta`、`set_flags`、`reward_once_id`、`next_event`。

## 槐荫借碗旧账（R35）

`city_huaiyin.json` 的 `bowl_*` 事件由 DataRegistry 合入槐荫对白，流程见 [borrowed_bowl.gd](../../scripts/world/borrowed_bowl.gd)。`world_flags` 中的 `bowl_mill` 为先发现石碾时的提示，`bowl_mark` 为查看碗底，`bowl_open` 为已开匣，`bowl_route` 保存 pot / herbs / escort 三选一，`bowl_message` 为收到宛城口信。护送选项要求许褚在出战队伍，议定后由脚夫持续提供。返井时由 `claimed_rewards.bowl_return` 统一控制结案奖励与第二只碗。旧档缺少这些键时按未发现处理，和护粮调查的 `huaiyin_cart` 独立。

## 许昌朱雀街旧灯签（R37）

`city_xuchang.json` 的 `lamp_*` 事件由 DataRegistry 加载到 `xuchang_events`（`xuchang_lines()` 返回深拷贝），流程见 [xuchang_lamp.gd](../../scripts/world/xuchang_lamp.gd)。`world_flags` 中的 `lamp_lantern_seen` 为抽看东石灯竹签，`lamp_sack_seen` 为初见西仓红绳纸包，`lamp_parcel_open` 为核对后拆看《急就篇》抄卷，`lamp_ink_early` 为先访书肆石槽时的早线索，`lamp_truth` 为推明真相，`lamp_route` 保存 `bright_lamp` / `apprentice` / `xunyu_school` / `guojia_ledger` 四选一。`xunyu_school` 与 `guojia_ledger` 分别要求荀彧或郭嘉处于当前出战阵容（待命不介入）。向朱雀街城南许昌灾民阿婶报喜时由 `claimed_rewards.xuchang_lamp_thanks` 统一防重发奖（回气丸 ×1、全队基础 35 JP 与对应德行）。旧档缺键时按未发现处理，与假军令囤粮案、屯田错籍案及孙子兵书完全独立。

## 柴桑渡的半块船牌（R38）

`city_chaisang.json` 的 `ferry_*` 事件由 DataRegistry 加载到 `chaisang_events`（`chaisang_lines()` 返回深拷贝），流程见 [chaisang_ferry.gd](../../scripts/world/chaisang_ferry.gd)。`world_flags` 中的 `ferry_shed_seen` 为抽看平粜粮棚北檐半块船牌，`ferry_railing_seen` 为查看东栈桥北石栏断索半块木牌，`ferry_matched` 为两半合拢，`ferry_cart_early` 为未合符先查旧粮车底匣时的早线索，`ferry_truth` 为推明清欠收条与暗礁草图来由，`ferry_route` 保存 `shoal_beacon` / `rope_coop` / `ganning_bells` / `lusu_fund` 四选一。`ganning_bells` 与 `lusu_fund` 分别要求甘宁或鲁肃处于当前出战阵容（待命不介入）。向集市柴桑老船夫交付船牌与清欠票时由 `claimed_rewards.chaisang_ferry_thanks` 统一防重发奖（金疮药 ×1、全队基础 35 JP 与对应德行）。旧档缺键时按未发现处理，与甘宁失米案、鲁肃平粜案及吕蒙三卷兵书完全独立。

## 宛西驿的半卷左氏（R39）

`city_nanyang.json` 的 `zuo_*` 事件由 DataRegistry 加载到 `nanyang_events`（`nanyang_lines()` 返回深拷贝），流程见 [nanyang_scroll.gd](../../scripts/world/nanyang_scroll.gd)。本支线打破三线索四福利模板，改走「南阳宛西古驿案几 → 许昌文渊书肆周文核信 → 返宛西合卷安顿」的跨城人情与武学传承线：`world_flags` 记录 `ny_scroll_found`、`ny_scroll_reunited`、`ny_scroll_ending`（`guanyu` / `zhaoyun` / `keeper`）及主角秘技资格 `qual_wanxi_zuozhuan`（对应 `skills.json` 新增主动技 `san_she_counter`「三舍蓄锋斩」）。关羽、赵云仅在当前出战阵容时介入（待命不介入）；独自核信需答《左氏》城濮旧事，独自托付古驿掌柜后日后携关羽或赵云回访仍可补悟剑理。结案由 `claimed_rewards.nanyang_zuozhuan_done` 统一防重发奖（分别赠【春秋义节印】【常山信马符】【宛西旧驿结】及全队基础 40 JP），不改动商店价格或行商系数。旧档缺键按未发现处理，且 `GameState.from_save_dict` 自动合并主角新增可研技能。

### R46 街坊与药肆

`city_huaiyin.json` 中的 `street_*` 由镇街按居民或物件 ID 读取。护粮后用 `_home`，禾儿仅在回镇后出现。满斗和禾儿用原有 `cart_replies` 区分开灶、暗号和默认情况。普通问答复用 `ask` / `reply`，可继续问或告辞。陆九在街面接续买药和密账选项，陈货郎在药肆柜台，两处共用 `collected_spots.chen_salt_ledger` 与背包检查。井边捎话用陈货郎留书回应，结案仍在井边。

## R56 槐荫胜归

护粮胜利后可随时参与，周伯复命与许褚入队均非前置。[街面对白](city_huaiyin.json)的 `letter_*` 由[家书脚本](../../scripts/world/huaiyin_letter.gd)按状态插入原话题。普通追问和告辞不推进。世界标记 `huaiyin_home_letter` 缺省为空字典，`asked`、`paper`、`thread` 三项可乱序。书案折信置 `folded`，再问禾儿确定 `route`（`carry` 替送或 `own` 亲送），最后主动找阿婆交信置 `delivered`。各步检查前置和重复，改变后保存剧情检查点。保留原 `huaiyin_cart` 回话，纪事从首次参与开始显示。

酒肆的 `huaiyin_tavern_knock` 独立记录夜汤是否送出。中途放下筷子不记录未完成节奏，回桌可重试。两事均无可领取的数值奖励，不影响原借碗、护粮结算和复命。
