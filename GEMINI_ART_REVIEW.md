# 槐荫镇 R57 美术核对简报

> 核对依据：`MISSING_ART_SPEC.md`、`docs/R57_HUAIYIN.md`、`assets/art_han25d/manifest.json`（未改动代码、未运行游戏、未操作 Git）。

## 一、已接入资源（勿重复生成）

### 1. R57 五位独立居民（P0 已实装，均在 `manifest.json`）
统一三头身、透明无底 WebP，画布均为 `160×256`：

| 角色 / ID | 方向 | 脚点 `(foot_x, foot_y)` | 实装路径 |
|---|---|---|---|
| 禾儿 (`huaiyin_heer`) | SW | `(80, 238)` | `res://assets/art_han25d/huaiyin_hd/residents/heer_SW.webp` |
| 赵翁 (`huaiyin_writer`) | SW | `(88, 238)` | `res://assets/art_han25d/huaiyin_hd/residents/zhaoweng_SW.webp` |
| 阿榆 (`huaiyin_rope`) | SW | `(83, 238)` | `res://assets/art_han25d/huaiyin_hd/residents/rope_ayu_SW.webp` |
| 鲁师傅 (`huaiyin_forge_master`) | SW | `(90, 238)` | `res://assets/art_han25d/huaiyin_hd/residents/forge_master_SW.webp` |
| 庄七 (`huaiyin_porter`) | NE | `(81, 238)` | `res://assets/art_han25d/huaiyin_hd/residents/porter_zhuangqi_NE.webp` |

*注：阿榆、鲁师傅、庄七已从共用船工 `sandbar_oarsman` 拆分；另有 `huaiyin_potter`、`huaiyin_potter_daughter`、`huaiyin_drug_porter`、`huaiyin_mill`、`huaiyin_watch_west`、`huaiyin_axle` 及固定劳作态 `huaiyin_axle_labor`、`huaiyin_loom` 已在库。*

### 2. 七张鼠标光标（已准备入库，未写入 `manifest.json`）
- **统一规格**：7 张均为 `32×32` 透明图，热点 `(6, 4)`，R57 复核已通过资产与实体映射校验。
- **已绑定槐荫/古渡探索（5 张）**：常态手形、门、查验（调查）、宝箱（宝物）、禁行。
- **已入库待后续交互绑定（2 张）**：抓取、拾取（现阶段未接入交互，勿重复生成）。

---

## 二、仍未完成项区分（客房 / 古渡 / 车夫及其他）

- **古渡（缺专属底图与遮挡层）**：当前复用无格河岸底图，`manifest.json` 仅有大世界外立面 `gudu_ford_exterior.webp` 及地表砖；缺独立高分河岸底图与分离的近岸树冠、棚顶透明遮挡层。
- **车夫（缺 4 人 × 2 态）**：五碗主线仅禾儿有独立 SW 站姿；其余 4 位车夫各自缺少受困、脱险两态，且五人独立分段营救尚未闭环。
- **醉月客房（缺独立可探索室内组）**：当前住宿仅为酒肆扣费与过夜反馈，并非可走客房；缺同 2:1 斜视可走楼梯、卧房底图与床帐前景。
- **其余已知缺口**：P1 比例重绘预审（陆九、缪伯、杜衡）、流民阿婆檐下抱包坐姿、缪家统一轴向屋门台阶/修坯矮案/餐桌（桌边斜率 `±0.5`）、母子递接信事件编排（8 张素材已预置 `huaiyin_hd/letter_event/` 但未编排，且需复核衣装一致性）。

---

## 三、最值得优先补齐的 5 个独立素材

1. **古渡独立高分河岸底图 + 近岸树冠/棚顶遮挡层**
   - **尺寸**：底图 `2560×1440`（无人物、无标记）；近岸树冠与棚顶拆为独立透明 WebP 遮挡层
   - **方向**：固定 2:1 等轴斜视、左上暖光
   - **脚点 / 关键坐标**：保留西北岔路 `(480, 310)`、西南官道 `(360, 1244)`、断桥 `(1692, 474)`、车位 `(1606, 664)`；树冠与棚顶按落地树干/立柱底心标锚点（参考 `ancient_locust_tree` 锚点 `180, 330`）
   - **参考路径**：`res://assets/art_han25d/exteriors/gudu_ford_exterior.webp`、`res://assets/art_han25d/terrain/river_mud.webp`、`res://assets/art_han25d/props/ancient_locust_tree_upper.webp`、`res://assets/art_han25d/props/grain_cart.webp`

2. **其余四名车夫「受困 / 脱险」双态立绘（4 人 × 2 态）**
   - **尺寸**：单张 `160×256` 透明无底 WebP（无自带地面阴影，保持各自同一身份与三头身比例）
   - **方向**：`SW`（严格独立绘制，不镜像补方向）
   - **脚点**：脱险站姿建议 `(80, 238)`（按实际不透明脚底逐张实标）；受困坐/蹲态另标臀部或膝部支撑点与鞋底落点
   - **参考路径**：`res://assets/art_han25d/huaiyin_hd/residents/heer_SW.webp`、`res://assets/art_han25d/huaiyin_hd/residents/rope_ayu_SW.webp`、`res://assets/art_han25d/huaiyin_hd/residents/porter_zhuangqi_NE.webp`

3. **醉月客房独立室内套件（可走楼梯 + 卧房底图 + 床帐前景）**
   - **尺寸**：卧房无角色剖面底图建议 `1280×720`（对齐规格书室内底图标准）；可走楼梯、床帐前景为独立透明 WebP
   - **方向**：严格 2:1 等轴斜视、左上暖光，建筑风格与酒肆衔接
   - **脚点 / 锚点**：楼梯按最下级踏步落地中线标锚点（参考 `stone_stairs` `360×266`, 锚点 `224, 260`）；床帐前景按床脚底边落地线标锚点以支持 Y-sort 遮挡
   - **参考路径**：`res://assets/art_han25d/buildings/tea_tavern.webp`、`res://assets/art_han25d/props/stone_stairs.webp`（室内构图尺度可对照规格书提及的 `shop_interior_han25d.webp`）

4. **流民阿婆檐下抱包靠墙歇脚坐姿**
   - **尺寸**：`160×256` 透明无底 WebP（保留白发、布包与现衣色，禁止压缩站姿充当坐姿）
   - **方向**：`SW`
   - **脚点 / 锚点**：在 `(80, 238)` 画布基准下，单独标注**臀部支撑点**与**鞋底落点**
   - **参考路径**：`res://assets/art_han25d/chars/refugee_woman/idle_SW.webp`（现用站姿 `89×210`, 脚点 `49, 207`）、`res://assets/art_han25d/huaiyin_hd/residents/heer_SW.webp`

5. **陆九（`huaiyin_drug_porter`）P1 三头身大头比例重绘版**（建议同批对照缪伯、杜衡）
   - **尺寸**：担子宽幅 `240×256` 透明无底 WebP（现用候选 `240×232`，需对齐 R57 三头身画布高度与头脸占比）
   - **方向**：`SW`（保留肩挑双筐宽幅，不镜像）
   - **脚点**：双足中点建议 `(120, 238)`（现用候选 `120, 226`；碰撞仅取双足底，不取筐宽）
   - **参考路径**：`res://assets/art_han25d/huaiyin_hd/lujiu_SW_candidate.webp`、`res://assets/art_han25d/huaiyin_hd/residents/heer_SW.webp`、`res://assets/art_han25d/huaiyin_hd/residents/forge_master_SW.webp`
