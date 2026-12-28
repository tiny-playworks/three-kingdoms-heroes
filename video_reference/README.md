# B1 素材交接（2026-12-27）

> 历史素材交接日志。R41 当前：S01–S05 正式静帧已经接入，S02/S04 MP4 均为候选，未接入运行时视频。两首音乐候选未通过日常BGM听感，不再生成重复素材。最终状态见 [音视频计划](../AUDIO_VIDEO_PLAN.md)、[资产台账](../docs/ASSET_TRACKER.md)。下文 quota/当晚安排不代表当前额度。

- `../art_reference/cloud_valley_observatory_target.webp`：观星台视觉参考，不是可直接铺设的可行走底图；拆分地面、台阶、仪器、前景遮挡。
- `../art_reference/cloud_valley_elders_sprite_sheet.webp`：三隐士站立候选，左南华、中于吉、右左慈；绿底抠图、统一脚点，暂非完整八向动画。
- `opening_s02_armillary_anomaly.mp4`：Gemini 生成原创浑仪异变 CG，实际 10 秒。原始视频保留作候选；验看画面、音轨和转码后再接入。Godot 原生视频播放器需要兼容格式（例如 Ogg Theora），不要直接将 MP4 当作已接入资源。缺视频时继续采用静帧完整序章。
- B1 后续：S01 现代博物馆静帧、观星台独立散件、可选 S04 视频。B2–B5 仍待逐批生产及实机验收。

- S01 已生成并下盘：../art_reference/opening_s01_museum.webp（2688x1512，静帧，现代青年背影、浑仪未异变）。

- 观星台散件已生成：../art_reference/cloud_valley_props_sheet.webp；洋红底 3列×2行：残盘、木桩、竹简石桌；石灯、台阶、栏杆。采用洋红抠色，不使用绿底算法（青铜/苔藓需要保留）。

- S04 原创观星台异变视频 opening_s04_observatory_anomaly.mp4 已下载，未验收/转码。
- B2 槐荫 NPC 表 ../art_reference/huaiyin_town_npc_sheet.webp：五列周伯/柳二娘/陈货郎/流民阿婆/阿顺，上SE下SW；阿顺两帧箩筐及头巾不一致，先使用固定上排或后续修正；绿幕抠色，脚点对齐。

- B2 黑风寨四敌双向静立 ../art_reference/blackwind_enemy_idle_sheet.webp：4列铁爪熊、盾匪、刀匪、弓手；上排正斜向、下排背斜向（须实查朝向映射），绿底，静立候选非攻击帧。

- B3 槐荫镇散件 ../art_reference/huaiyin_town_props_sheet.webp，3列×2行洋红底：古槐、单独树冠、石龛；古井、木碑、粮车。树冠是相近但非像素完全一致，遮挡层需按树实际图对齐或从完整树拆分，勿硬叠。

- 世界图独立地标外观 ../art_reference/world_location_exteriors_sheet.webp：洋红底3列×1行，左云谷、中槐荫镇、右古渡枯林。需抠色、校准地形与入口锚点，古渡木栈桥需与水岸贴合。
- B5 候选 ../audio_reference/town_huaiyin_morning_market.mp3（Gemini 原创新曲 Dawn Over the Gates），先试听验收，旧阴森音乐不作为日常BGM。

- B3 室内候选 ../art_reference/huaiyin_interiors_diptych.webp：左醉月酒肆、右百工药肆，中线分隔，白底房屋剖面，边缘有轻微裁切，优先作为布局/材质参考，按实景碰撞与角色比例验证后选用，不直接冒充可走底图。新版市井曲制片人试听有少量人声，暂不采用正式 BGM；今晚不再生成音频和视频。

- B3 古渡战场干净底图 ../art_reference/gudu_battlefield_clean.webp，古渡岸边枯林、宽阔荒土中央、右上栈桥水岸、外围树木栅栏；无烘焙棋盘/角色，使用实际棋盘地形遮挡与独立碰撞/障碍物坐标，优先定向战场图对齐与截图验证。

- B4 主角 4×4 正方向步态候选 ../art_reference/lin_qingyun_walk_cardinal_retry.webp，绿底，行1 S、2 W、3 N、4 E。前后方向左右脚有变化，侧面各列步态很接近，有重复帧；不当成完整4帧成熟动画，先核对每格及剑侧和既有静立比例，选可用帧或继续用现有斜向步态。

- 大地图高清地表候选 ../art_reference/world_terrain_tilesheet.webp，3列×2行，第一行草/黄土/草土，第二行碎石/林地落叶/河滩湿泥。裁切成独立材质，做边缘接缝校验和自然混合；用于同一世界坐标的局部探索绘制，M总览保留地理形状，用实际地图数据连接，不是让人物直接在糊字总图上走。最新Gemini网页限额已达到，提示03:42重置；本夜按制片人要求暂停新图/音视频，不切账号。
