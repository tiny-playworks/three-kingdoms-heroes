# R57 Gemini Nano Banana 3 候选资产（2026-12-29 晚）

实际生成七张原图；初审后拆分/归一化为 14 个可用候选 WebP，另保留 7 张全分辨率压缩参考 WebP（原始 PNG 已移至 Windows 下载目录的三国原图归档，不入 Git）。
这些是候选资源，并非已接入游戏、未宣称玩家验收。

| 候选 | 数量 | 规格 / 备注 |
|---|---:|---|
| apo_rest_SW_candidate.webp | 1 | 160×256，阿婆倚墙休息；坐姿以臀部支撑点定位，不按站姿脚点硬贴 |
| shisheng / mancang / tianqi / alu 的 bound_SW 与 free_SW | 8 | 160×256，四人受缚坐姿、解绑站姿，两态同一比例，以实际支撑点校准 |
| lujiu_SW_candidate.webp | 1 | 240×256，陆九担货，三头身，脚点约 (120,238)，扁担碰撞不扩大人物身体碰撞 |
| gudu_ford_candidate.webp | 1 | 2560×1440，探索景观而非战棋，独立生成，旧锚点与新几何尚未比对；不得直接替换现图造成穿墙/漂浮/出口错位 |
| zuiyue_guestroom_candidate.webp | 1 | 1280×720，客房，后房床铺与前部楼梯，道路需单独校验 |
| guestroom_curtain_candidate.webp / guestroom_stairs_candidate.webp | 2 | 466×512 / 441×512，真透明，单独摆放，注意前景遮挡和楼梯落地 |

视觉初审通过：各组角色服色和体态可区分，车夫成对一致，场景色调统一；未对全部运行时坐标、图层、交互与方向进行验证。
下轮优先由 Codex 做古渡探索/战斗转换、候选图合理接入、NPC脚点、房间门口与幕帘遮挡、车夫解绑状态及任务节奏；对不合适资源直接淘汰或重生，不要求全用。
不需要重复生这七张；同一主分支，无工作树。保持 R57 本地既有改动及实际试玩发现，不要重新做整套回归而错过本轮细节。每次提交同步 TODO/FUTURE/FINISHED；五个有意义基线再做完整对比。

## 导演复审（22:59，优先于上面初审结论）

实际与既有原图并排比较，而非只验证尺寸和落盘：
- 通过：阿婆抱包坐态（与原白发蓝补丁衣同人）、陆九（旧图约4头身，新图更贴近统一3头身）、满仓、阿禄两态。仅这些6个单体可优先进入接入验证。
- 暂不采用：古渡 v1 几乎完整复刻现用战斗底图，虽色调正确且高清，但没有独立探索空间价值；必须等新增布局 v2。
- 暂不采用：石生、田七太像已有禾儿、阿榆改色；要求通过年龄、脸型、发型、职业服饰轮廓区别，双态一致。
- 暂不采用：客房 v1 床垫不合汉代木榻，底图已绘楼梯而另有独立楼梯会重复；前景床帐为整圈架子，容易挡住室内过多区域。要求按现有木榻参考重画，楼梯和前半床帐独立。
- Gemini 已开始 v2 返工：gudu_ford_v2.png、gudu_occluders_v2.png、cartmen_distinct_v2.png、zuiyue_guestroom_v2.png、guestroom_props_v2.png。禁止将上述暂不采用的 v1 当定稿；等实际新图审完再决定。

## v2 实际交付与复审（23:13）

五张原图实际落盘后验证尺寸/透明并按具体像素间隙拆分，已转换11个候选WebP。拒绝的v1单体及重复场景已经移出项目至原图归档的 rejected_v1 文件夹，不会误接入；原始PNG也统一放在下载目录归档。v1两张车夫母表保留仅供满仓、阿禄的参考，不应再裁旧石生/田七。

最终优先接入清单（17件）：
- 阿婆 apo_rest_SW_candidate.webp，陆九 lujiu_SW_candidate.webp，满仓、阿禄的 bound/free 两态（原v1已通过，共6件）。
- 石生、田七 *_bound_SW_v2_candidate.webp 和 *_free_SW_v2_candidate.webp 共4件；与旧禾儿、阿榆的脸型和衣服轮廓区别明显，三头身一致，束绳状态区分清晰。
- gudu_ford_v2_candidate.webp 2560×1440，新的可绕行河岸路、中心土丘、独立东南断桥、靠岸码头。和旧战斗场景保留地貌语言但明显新增布局；必须重新布置碰撞与出口，不能套用旧坐标。
- gudu_reeds_v2_candidate.webp 352×392、gudu_shed_roof_v2_candidate.webp 473×252、gudu_tree_canopy_v2_candidate.webp 410×307，透明前景。按实际图层使用；底图已有木棚屋顶，禁止原样重复叠屋顶；若不适配就不放。
- zuiyue_guestroom_v2_candidate.webp 1280×720，木榻草席叠被、正常门框、没有内嵌楼梯/床帐；参考现有酒肆剖面，色彩和材质相配。
- guestroom_curtain_v2_candidate.webp 411×512、guestroom_stairs_v2_candidate.webp 431×512，前半帘与短梯。实际比例和门/榻轴角需现场检查，楼梯不落地或无法匹配就不用。
所有通过仅指美术视觉初审，不等于游戏内方向/脚点/透视/遮挡或用户验收；不强行采用所有图。

## R57 同轮运行时接入（覆盖初审候选目录）
13 件正式使用资产移至 assets/art_han25d/huaiyin_hd/r57_gemini/（不重复保存同一 WebP）；十个人物状态、古渡探索图、客房图和独立床帐已在运行时绑定。四件余项（gudu_reeds_v2_candidate、gudu_shed_roof_v2_candidate、gudu_tree_canopy_v2_candidate、guestroom_stairs_v2_candidate）留在本候选目录，不接入：新河岸图已绘植被与棚顶，短梯未贴合门槛。已重新制作古渡实际碰撞和出入口、获救状态，客房经刘二娘对话进入、可下楼返回。静态专项过关，不替代玩家验收。