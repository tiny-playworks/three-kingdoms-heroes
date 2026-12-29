# 2D 运行架构与立体美术中间态（用户补充要求 2026-12-26 23:40）

> **当前基线 R41（2026-12-28）**：角色、场景、音视频逐项状态看 [素材台账](docs/ASSET_TRACKER.md)，优先缺口看 [MISSING_ART_SPEC.md](MISSING_ART_SPEC.md)。下方首批候选记录为历史交接，已不等同未完成。
- 运行时仍使用 Godot 纯 2D；不加载 3D 模型、不做实时 3D 场景、不做视角旋转。固定斜视视角，建筑体积与角色方向必须在画面上可信。
- 允许离线使用 Blender 等 3D 工具作为美术中间步骤：模型统一比例和相机角度、材质与光源，再预渲染透明精灵/WebP、建筑和场景层。最终供 2D 引擎使用的是图像，不是游戏运行时模型。不强制一开始进行大量建模。
- 无论纯手绘或预渲染，都用统一的相机/光照方向、脚点锚定、遮挡层与Y-sort、方向帧一致、阴影落地、室内外过渡；战棋使用独立斜视网格与可读的行动范围/时间线。美术原型优先验证上述质感与机制，而非堆数量。
- 原作资料确认斜视2D视觉，原美术是否3D预渲染尚无可靠制作资料验证；此处是重制方案，不是假定原版工艺。

首张原创 Nano Banana 3 城镇视觉目标已保存：art_reference/town_visual_target.webp（2560×1600）。只作配色、建筑体积、路面层次、角色比例、脚点遮挡参考，不把整张图硬贴作可操作场景。后续拆分原创场景、建筑、人物动画资源，保持相同镜头。

Gemini 已保存风格 @han_25d_town（汉末古风2.5D小镇）；主角林青云四向候选设定 art_reference/lin_qingyun_idle_four_directions.webp。绿背景需抠图、校齐脚点、尺寸、方向和佩剑位置，仅为候选。用同一角色参考扩充行走/战斗帧。原图统一归档在用户本机 Downloads/ThreeKingdomsArt。

首批 @han_25d_town 候选资产：lin_qingyun_walk_four_directions.webp（16帧中第3行末帧、第4行首帧朝向明显不一致，部分步态重复，不能直接整表当动画）、town_buildings_sheet.webp（酒肆/药铺/民居/兵器铺）、xu_chu_idle_four_directions.webp。先切割/去绿/去绿色溢出/对齐真实脚点并检查角色武器跨方向的固定侧别，不替换玩家已可玩的实现直到验收。最新用户建议：主角及可招募队友采用八方向独立站立和连续行走帧，战斗动作按实际出招方向合理复用；普通NPC只需少量四方向或固定朝向。运行时纯2D，不能因八方向再做实时3D。首轮四向图作为角色身份/画风参考，后续补八向，不强行镜像导致佩剑/战锤换边。

00:22 新增主角及许褚八向静立候选：art_reference/lin_qingyun_idle_eight_directions.webp、xu_chu_idle_eight_directions.webp。排列2行4列，行1 S SW W NW，行2 N NE E SE，人工看过均有八个不同方向；武器侧别与脚点仍需统一检查。此为静立，不是八向行走动画。后续需按实际方向逐组生成行走/战斗动作，而非整表冒充。

## 云谷观星台候选（2026-12-27）
- `art_reference/cloud_valley_observatory_target.webp`：Gemini 原创 2560×1600 斜视场景概念图。保留青石平台、浑仪、亭阁、演武区和出谷石阶的空间参考；非直接可行走地图，无人物/UI。后续拆分可独立使用的建筑、道具、地形和遮挡层，并配合实际碰撞与导航。

## 跨账号美术风格包
- [han_25d_town 可迁移规范与提示词](art_reference/HAN_25D_TOWN_STYLE.md)，配合同目录参考图，无需绑定任何 Google 账号。

## R41 地图美术与实际探索

当前纯 2D 六材质砖合成 4308×3580 近景地表，地面与 M 总图共享世界坐标，非整张概念图充当可行走场景。树干、城门、地标和水岸使用独立遮挡/碰撞数据；道路只作引导。最新 [实机场景](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/155_r41_field.webp) 与 [总图](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/ccdeb6d0228af6574b0887f924498af76694ccc9/docs/screenshots/160_r41_atlas.webp)，进一步生成时优先补多样树形、山脚坡体层次、浅滩或自然界标，与现有美术角度一致，不要批量生重复城市或已有立绘。
