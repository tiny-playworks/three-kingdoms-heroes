# 结构化事件与对白数据规范（`data/dialogue/`）

> 目标：将人物篇、城市篇、主线与支线对白全部沉淀为**结构化、可直接接入 Godot 引擎的 JSON 事件数据**，支持 `{player_name}` 动态替换、智/仁/勇与队伍构成条件分支、一次性领奖防重锁，确保文本密度与人物质感扎实丰满，而非干瘪表格。

## 目录组织规范
- `data/dialogue/prologue_cloud_valley.json` — **主线·序章篇**：云谷观星台苏醒、三隐士立场交锋、演武坪教学、出谷与首枚星枢复盘。
- `data/dialogue/hero_xu_chu_huaiyin.json` — **人物与城市示范篇**：槐荫镇众生相 + 许褚完整双路线事件、战前/战后世界变化与入队后队友闲谈。
- 后续扩展命名规范：
  - 人物篇：`hero_<char_id>.json`（含初遇困境、双解法、归位对话、正式入队、队伍联动彩蛋、闲谈）
  - 城市篇：`city_<city_id>.json`（含本地商铺、民生支线、传闻更新、隐藏调查点）
  - 主线/阵营篇：`main_<faction_or_pivot>.json`

## 字段约定
- `event_id`：全局唯一事件键。
- `conditions`：触发前置（如 `quest_stage`、`has_hero`、`min_virtues`、`missing_flag`）。
- `lines`：对白数组；`speaker` 为 `"{player_name}"` 时自动渲染为玩家自定义姓名；`text` 内所有 `{player_name}` 经 `GameState.format_text()` 替换。
- `choices`：分支选项，支持 `style`（`jade` 智/仁倾向、`crimson` 勇/战倾向）、`virtue_delta`、`set_flags`、`reward_once_id`、`next_event`。
