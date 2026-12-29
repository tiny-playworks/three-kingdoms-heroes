# R20：人物菜单体验重构（真人试玩反馈，P0）

> 本文保留 R20 改造前问题与验收目标。R20/R21 已实施，实际 [状态页](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/80_r20_menu_status_1280x720.webp)、[研习](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/82_r20_menu_skills_learn_1280x720.webp)、[装备](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/83_r20_menu_equip_compare_1280x720.webp)、[队伍](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/85_r20_menu_party_1280x720.webp)；原版 UI 实机补充来源见 [研究 §7](../REFERENCE_ANALYSIS.md#7-2026-12-28-原版实况补充取证大世界移动ui-与战斗)。R41 未进行新菜单改造。
日期：2026-12-27。来源：制片人上午试玩；先完成 UI 重构，再扩张城市。开场动画尚未完成，暂缓，不阻断本轮。

## 证据与差距
- R20 改造前实机：docs/screenshots/53_r13_party_gear_and_secret_art.webp（右侧文字及按钮被裁切）；docs/screenshots/74_r18_lusu_party_squad_jp.webp（角色履历、编队、装备、技能装备、技能学习同时呈现，阅读负担很大）。
- R20 改造前实现：scripts/ui/hud_overlay.gd 的 _rebuild_party_modal 使用三列及多个 ScrollContainer，默认横向滚动可出现；是架构和最小尺寸/换行问题，不是仅改主题颜色。
- 原版 2002 河洛/东方演算《三国群侠传》：同期攻略明确记载右键打开主菜单，状态、技能、物品、装备、队伍、系统各自独立；状态页可查看当前装备和技能摘要，但学习/装备技能和更换装备分别在独立界面；队伍包含团队、纪事、功绩、历史等。原版的技能装备格与学习入口分开，鼠标滚轮可翻页。以下为结构证据，未取得可确认的原版人物菜单高清截图；不要以同名网游图伪作原版。
  - https://article.ali213.net/html/1213.html （同期全攻略）
  - https://gl.ali213.net/html/2002/4288.html （同期试玩攻略）
  - https://www.bilibili.com/video/BV1DT411V77u/ （原版实况，视觉参考待核对到具体菜单画面）
  - https://www.bilibili.com/video/BV1kE41187di/ （技能实况参考）

## 原创重制目标
1. 统一游戏内菜单：状态 / 技能 / 装备 / 物品 / 队伍 / 纪事 / 系统。探索时右键或 Esc/菜单键打开并能关闭；战斗右键取消规则不变。选中的角色与页签保持，退出恢复探索。
2. 状态：大立绘/头像、姓名称号、等级、EXP/JP、生命内力与关键数值；当前装备/已装技能用小图标摘要。履历/人物介绍独立短页或折页，不塞长段落。不要把编队、购买/学习按钮挤在状态页。
3. 技能：角色切换；独立研习和装配两个视图，按现有类型/流派分类；固定可用 JP、已装备槽位、技能图标、选中项详细属性和前置条件；点击学习/装备明确反馈，保留现有规则与存档。
4. 装备：角色装备位、同类型可选物品、换装前后属性对比，支持卸下；物品页另有分类、库存和使用操作。队伍页集中出战/待命与师承入口。
5. 视觉：保留汉末手绘世界的古典质感，原创木/铜/纸纹与清晰图标，避免文本卡片瀑布流和后台管理表格；固定画面布局，操作一目了然。无需完全照搬原作像素布局。
6. 禁止横向滚动条（所有菜单与不同窗口比例）；禁止长说明撑出容器、按钮被裁切。有限列表采用分页或局部纵向滚动（必要才用，优先可见分组/翻页），而不是整个角色页纵横滚动。
7. 先交付实际状态、技能、装备与队伍页面的 WebP 截图（1280×720、1920×1080、缩小窗口；至少主角+6名将，中文长技能与满库存）。对真实画面可读性、切换和零横向溢出负责。针对性 UI 测试，验证学习/装备/技能槽/出战与存档兼容；不必重复无关剧情测试。不得更改用户现有存档。
