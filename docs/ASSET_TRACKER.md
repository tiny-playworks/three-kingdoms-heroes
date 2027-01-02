# 运行资源与候选状态

**当前基线：R68 [#39](https://github.com/tiny-playworks/three-kingdoms-heroes/pull/39) 已合并。** 机器可读源为 [manifest](../assets/art_han25d/manifest.json)、运行时 `assets/` 和实际场景引用；`art_reference/`、`audio_reference/`、`video_reference/` 是人工参考/候选，不是运行资产，不凭文件数算完成。

| 类别 | 已接入（当前概览） |
|---|---|
| 云谷 [#46](CLOUD_VALLEY_LAYOUT.md) | [运行切图](../assets/art_han25d/valley/)由获准原图转换。C1 山地、C2 石径坡缘、C3 门楼与三饰、C5 药畦与药具、H1 左慈屋、H2 南华书房、H3 于吉药舍及 I1 窗墙已接入。三屋各有墙基、前柱、屋檐，每屋同源同锚。晒架只放一份完整层。地面、反向墙、室内门框及部分家具复用现有件。I1 其余三件未用，候选源图留库外。待玩家近景验收。 |
| 主角、许褚 | 原生八向步行；R68 主角剑 E 攻受、锤轴向图集，许褚新增 E/S 攻受。部分旧攻击与受击缺方向，不能称全套。 |
| 槐荫 | 11名独立身份及头像；四真实工位、桑娘红线事件、古渡断桨匹配拾取；工位不当步态。 |
| 许昌 | 老邢/赵三与程简/阿满/军吏独立静姿和头像；独立甲兵铺/书肆，炉火事件按状态呈现。 |
| 战斗 | 既有独立敌兵；R68刀/盾、熊、弓手及郭嘉/荀彧指定方向动作，缺向回退、不重复结算。 |
| 世界 | 四城可进、云谷与古渡；R67共享遮挡；R68六类植被、七地图散件、六柴桑状态道具，原碰撞依旧。 |
| 开场与声音 | 五张正式静帧、三首原创 BGM、31 个既有 CC0 Foley 及 R70 新增 13 个原创程序化音效/环境层（`hammer_swing`/`staff_swing`/`sword_cut`/`spear_pierce`/`staff_knock`/`shield_contact`/`ward_chime`/`body_hurt_1..2`/`ko_fall` 及 `amb_field`/`amb_street`/`amb_room`，均登记 `SOURCES.json` 并已接通事件与声场）；两段可选视频未入运行。待喵总戴耳机实机终验。 |

R68 195 初审候选中 182 素材单位正式绑定，163 个新 WebP（锤20帧合一图集），13 件未进口；[具体台账及证据](R68_ART_INTEGRATION.md)。保留已有参考源和许可等资料；只在新增/替换有效资产时更新本页及 manifest，不复制每轮历史表。缺口见 [MISSING_ART_SPEC](../MISSING_ART_SPEC.md)，历史明细见 [清理前台账](https://github.com/tiny-playworks/three-kingdoms-heroes/blob/2e7219b1fc7f97d6e73ac3f8dfecb1bb62cef83a/docs/ASSET_TRACKER.md)。
