# R66 · 槐荫镇十一名居民独立身份美术

基于 R65 #36 合并后的 main a209977，单独分支 feat/huaiyin-resident-art-r66。仅替换槐荫旧借脸静态身份，不改剧情、奖励、地图、居民位置、任务机制、既有专属角色。

|人物|旧借用皮肤|actor ID|原生方向|脚点|
|---|---|---|---|---|
|老船户·申叔|elder_zhou|ferryman|SW|78,226|
|酿酒人·顾翁|elder_zhou|brewer|SE|81,226|
|收药的罗婆婆|refugee_woman|weigher|SW|79,226|
|跑堂·喜子|courier_ashun|tea_runner|SE|66,226|
|磨刀人·阿木|courier_ashun|forge_helper|SE|73,226|
|铁铺伙计·小石|courier_ashun|smith|SE|80,226|
|送菜的阿绫|courier_ashun|basket|SE|66,226|
|浣衣人·杏儿|liu_erniang|wash|SE|84,226|
|拣药人·兰姑|liu_erniang|herbalist|SE|76,226|
|采药人·陶青|liu_erniang|apprentice|SE|80,226|
|卖种的荆嫂|refugee_woman|seeds|SE|80,226|

每人 160×232 透明独立斜视静姿 assets/art_han25d/chars/huaiyin_<id>/idle_<方向>.webp 与 200×200 头像 assets/art_han25d/portraits/huaiyin_<id>.webp；3 张生成 atlas 非运行参考 art_reference/r66_huaiyin_residents_{01,02,03}.webp。统一三头身、项目色调、实际脚点。每人仅有一真实方向，不镜像。

HuaiyinResidentArt 视觉层保留原 actor ID；共用 _worker 选择其真实现用方向，不再染色；对白显式头像优先，否则精确识别原始发言人全名，不匹配玩家姓名或叙述。原借用源角色保留。百科仍按发现解锁，头像同一映射；原近景气泡 UI 保留，不强制增加大头像面板。已搜查实际出场、角色名、发言人常量、分支对白；目标全部通过共用创建和对白映射，没有发现为这 11 人另指定旧动作/旧头像的分支。

## Mac Godot 4.8 隔离验证

- 导入无错误，全库单测 **503/0**（新增 57 项，旧基线 446）。
- 标题→新档→云谷→世界图→槐荫，逐一真实鼠标接触街道七人及药肆、铁铺、酒肆四人，**200 项通过**。每人检查 actor ID、真实 single pose、渲染方向、禁止镜像、无染色、真实资源路径、负脚点偏移、实际发言者头像纹理、发现后百科肖像一致；共 22 张场景与对白画面。
- 隔离目录 .godot/r66-verify/ 设置 HOME、APPDATA、LOCALAPPDATA、USERPROFILE、TMPDIR、TEMP、TMP 为该目录。Godot Mac 4.8 --headless --audio-driver Dummy --path "$PWD" --import --quit；--headless --audio-driver Dummy --path "$PWD" res://tests/unit_suite.tscn； --path "$PWD" --audio-driver Dummy --position -6600,0 --resolution 1280x720 --fixed-fps 60 --max-fps 240 --disable-vsync --quit-after 60000 res://tests/e2e_r66_residents.tscn -- --r66-verify。图形测试拒绝 headless 和非隔离 APPDATA。日志和截图留本地忽略目录，不提交。
- 未验证：所有任务分支结局、真实旧存档及冷启动、其他方向与全动画、实音、高 DPI 及玩家最终视觉认可。各人仍缺七原生方向及全部走路/劳作/战斗帧，manifest 如实登记。许昌其余独立人物资产另批；不涨分、不关闭部分 Issue，R69 复审不变。

- 实拍总览 scene-review.jpg 为接近前取景：陶青受既有屋顶遮挡、荆嫂在树冠下、阿绫靠截图边缘；不能据此宣称这三人全身完整目视。对应近距离对白截图与全 11 人素材预览可辅助核对。上述遮挡属于现有场景取景，本轮未改场景。
