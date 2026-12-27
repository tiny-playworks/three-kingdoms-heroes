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

两种调查共用原有 `comfort_refugee` 一次性标记，独立于智取或强攻。旧档有标记却无调查值时不猜测选择，保留原结算，回访使用通用对白。独自取胜后可在酒肆补邀许褚，保留任务阶段与战利品。回谷仍沿用 `cv_debrief_1_done`。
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
