extends RefCounted

# The dial shows an earlier moment. This is a portrait scene, never a
# teleport or an unlock of a walkable town. Keep all old quest receipts.
const FIRST := {
	"guanyu":["解良镇","关羽","蒸笼揭开，街上只剩最后两个馒头。红脸汉子退了客人的钱，把热的揣进怀里。",
		"这两个不卖。家父牙口不好，家母又总把软的留给他。劳驾让一让，街口的车还得赶在封关前走。","雾散了。五重关隘一闪而过，身后又是宛西古驿。青衣人正挡在追兵面前。"],
	"zhaoyun":["北平","赵云","城头换了三遍更鼓，银枪仍横在门洞。有人把一封求救的血书递进来。",
		"公孙将军还困在营里。给我一匹快马。等百姓最后一辆车过了这道门，我再走。","马蹄声落在博望道上。驿边那位枪客回过头来，正听着流民的哭诉。"],
	"xunyu":["长安道观","荀彧","残盘映出一间书房。案上摊开几卷旧书，一张写满人名的薄纸压在书下。",
		"道长再容我借一夜。书上说量地授田，这张纸上却有四十户人家，册上查不出一亩地。","纸边的墨迹洇开，映回许昌官署。一位持笏的文士走到田契前。"]
}
const LEGACY := {
	"guanyu":["nanyang_guanyu_resolved","nanyang_pursuit_cleared"],
	"zhaoyun":["nanyang_zhaoyun_started","nanyang_zhaoyun_resolved","bowang_rescue_cleared"],
	"xunyu":["xunyu_tuntian_started","xunyu_tuntian_resolved","xuchang_tuntian_won"]
}

static func shown(id: String) -> bool:
	if GameState.has_met(id) or GameState.world_flags.has("origin_"+id):
		return true
	for flag in LEGACY[id]:
		if GameState.world_flags.get(flag,false):
			return true
	return false

static func recall(dialogue: DialogueBox, id: String, refresh: Callable) -> bool:
	if shown(id):
		return false
	var row: Array = FIRST[id]
	dialogue.dialogue_finished.connect(func():
		GameState.world_flags["origin_"+id] = true
		refresh.call()
		GameState.save_story_checkpoint()
	,CONNECT_ONE_SHOT)
	dialogue.start_dialogue([
		{"speaker":"浑仪旧影","title":row[0],"text":row[0]+"。"+row[2]},
		{"memory_only":true,"speaker":row[1],"title":row[0]+" · 旧影","portrait":"res://assets/art_han25d/portraits/"+id+".webp","text":row[3]},
		DialogueBox.player_line("残盘暗了下去。解良老人仍攥着那张状子，等我开口。" if GameState.current_scene == "nanyang_main_street" else row[4])])
	return true
