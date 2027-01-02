extends Node

# Targeted P0 #11 UI verification suite:
# - Real multi-hero, multi-item, multi-quest save fixture
# - Real mouse/key/wheel/drag interaction across all 7 pages + companion modals
# - Anti-spoiler, non-click-through, R70 audio independence, and 1280x720 + 1920x1080 layout checks
# - Shared entry point verification across Cloud Valley, Huaiyin, Xuchang, Nanyang, Chaisang, Overworld

const SHOT_DIR := "res://docs/screenshots/p0_ui/"
const Ledger := preload("res://scripts/systems/behavior_ledger.gd")

var _passed := 0
var _failed := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run")

func _check(cond: bool, label: String) -> bool:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
		return true
	_failed += 1
	printerr("[FAIL] %s" % label)
	return false

func _wait_frames(n: int = 6) -> void:
	for _i in range(n):
		await get_tree().process_frame

func _ensure_shot_dir() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))

func _capture(filename: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_webp(ProjectSettings.globalize_path(SHOT_DIR + filename))

func _collect_buttons(root: Node, out: Array[Button]) -> void:
	for c in root.get_children():
		if c is Button and c.is_visible_in_tree():
			out.append(c)
		_collect_buttons(c, out)

func _collect_labels(root: Node, out: Array[Label]) -> void:
	for c in root.get_children():
		if c is Label and c.is_visible_in_tree():
			out.append(c)
		_collect_labels(c, out)

func _find_button_by_prefix(root: Node, prefix: String) -> Button:
	var btns: Array[Button] = []
	_collect_buttons(root, btns)
	for b in btns:
		if b.text.begins_with(prefix) or b.text.contains(prefix):
			return b
		var child_lbls: Array[Label] = []
		_collect_labels(b, child_lbls)
		for l in child_lbls:
			if l.text.begins_with(prefix) or l.text.contains(prefix):
				return b
	return null

func _has_text(root: Node, phrase: String) -> bool:
	var lbls: Array[Label] = []
	_collect_labels(root, lbls)
	for l in lbls:
		if l.text.contains(phrase):
			return true
	var btns: Array[Button] = []
	_collect_buttons(root, btns)
	for b in btns:
		if b.text.contains(phrase):
			return true
	return false

func _audit_layout(root: Control, label: String) -> void:
	var vp := get_viewport().get_visible_rect()
	var frame_rect := root.get_global_rect()
	_check(frame_rect.size.x > 400.0 and frame_rect.size.y > 300.0, "%s: frame has valid size (%s)" % [label, str(frame_rect.size)])
	_check(frame_rect.position.x >= -1.0 and frame_rect.position.y >= -1.0 and frame_rect.end.x <= vp.size.x + 1.0 and frame_rect.end.y <= vp.size.y + 1.0,
		"%s: frame inside viewport %s (rect=%s)" % [label, str(vp.size), str(frame_rect)])
	var bad_hscroll := 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is ScrollContainer:
			if n.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
				bad_hscroll += 1
		for ch in n.get_children():
			stack.append(ch)
	_check(bad_hscroll == 0, "%s: zero horizontal scrollbars enabled" % label)

func _send_mouse_click(pos: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT, pressed := true) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = pos
	ev.global_position = pos
	Input.parse_input_event(ev)

func _send_key(keycode: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.pressed = true
	Input.parse_input_event(ev)

func _seed_rich_fixture() -> void:
	GameState.reset_new_game("林青云", false)
	GameState.gold = 680
	GameState.wisdom = 18
	GameState.benevolence = 16
	GameState.courage = 15
	GameState.world_flags["cv_awakened"] = true
	GameState.claimed_rewards["cv_starter_kit"] = true
	GameState.quest_stage = 2
	GameState.world_flags["bowl_tags"] = "lost" # Real failed quest example
	GameState.world_flags["xuchang_people_calmed"] = true
	GameState.world_flags["quotes"] = {"槐荫 · 汝南茯苓药材": 42, "柴桑 · 汝南茯苓药材": 76}
	Ledger.record({
		"event_id": "huaiyin.p0_verify.fixture",
		"quest_id": "grain",
		"actor": "elder_zhou",
		"place": "huaiyin_town",
		"outcome": "helped",
		"polarity": "positive",
		"cost": "",
		"witnesses": ["elder_zhou"],
		"spread": ["huaiyin_town_square"],
		"summary": "应下周伯古渡护粮之托，先行查访镇中线索。"
	})
	# Recruit 4 companions -> 5 total party (4 active squad + 1 reserve bench: lusu!)
	GameState.recruit_hero("xu_chu")
	GameState.recruit_hero("guojia")
	GameState.recruit_hero("guanyu")
	GameState.recruit_hero("lusu")
	GameState.party["lin_qingyun"]["level"] = 3
	GameState.party["lin_qingyun"]["exp"] = 140
	GameState.party["lin_qingyun"]["jp"] = 240
	GameState.party["xu_chu"]["jp"] = 180
	# Diverse authentic inventory (consumables, weapons, armor, accessories, trade goods, quest/scroll/collection)
	for iid in [
		"jinchuang_balm", "jinchuang_balm", "jinchuang_balm",
		"cloud_valley_herbs", "cloud_valley_herbs",
		"huiqi_pill", "huiqi_pill",
		"forge_saber", "forge_spear", "forge_bow", "forge_hammer",
		"qinglong_guandao",
		"xuantie_chainmail", "jiangdong_scale_armor",
		"qingyu_pendant", "wuxue_jade_slip", "iron_guard_charm",
		"trade_runan_herbs", "trade_nanyang_tea", "trade_xuchang_scrolls",
		"armillary_shard", "jixing_scroll", "salt_ledger", "star_rubbing_1", "aged_herbal_wine"
	]:
		GameState.add_item(iid, 1)

func _run() -> void:
	if get_tree().current_scene == self:
		get_tree().current_scene = null
	_ensure_shot_dir()
	_seed_rich_fixture()

	# 0. Verify all 73 items in DataRegistry resolve to real icon art (69 p0/items/*.webp + 4 forge_atlas)
	var missing_icons: Array[String] = []
	for iid_raw in DataRegistry.items.keys():
		var iid := String(iid_raw)
		var it: Dictionary = DataRegistry.get_item(iid)
		var b := HanIconBadge.for_item(it, 48.0)
		var has_real := b.item_texture != null or b.icon_kind.begins_with("forge_")
		b.free()
		if not has_real:
			missing_icons.append(iid)
	_check(missing_icons.is_empty(), "All %d DataRegistry items resolve to real painted icons (missing=%s)" % [DataRegistry.items.size(), str(missing_icons)])

	# 1. Verify unified entry across ALL major scenes (Cloud Valley, Huaiyin, Xuchang, Nanyang, Chaisang, Overworld)
	for entry_id in [
		"cloud_valley_observatory",
		"xuchang_main_street",
		"nanyang_main_street",
		"chaisang_main_street",
		"overworld_map",
		"huaiyin_town"
	]:
		SceneRouter.go_to(entry_id)
		await _wait_frames(12)
		var sc := get_tree().current_scene
		var has_hud := sc != null and "hud" in sc and sc.hud != null and sc.hud.menu_modal is GameMenuModal
		_check(has_hud, "Scene '%s' mounts unified GameMenuModal" % entry_id)
		if has_hud:
			sc.hud.open_menu_tab("status")
			await _wait_frames(4)
			_check(sc.hud.is_modal_open() and sc.hud.menu_modal.active_tab == "status",
				"Scene '%s' opens P0 UI status tab cleanly" % entry_id)
			sc.hud.close_modals()
			await _wait_frames(3)

	# Stay in Huaiyin Town for full 7-page interactive & visual verification at 1280x720
	var town := get_tree().current_scene
	var hud: HudOverlay = town.hud
	var menu: GameMenuModal = hud.menu_modal
	var player_pos_before: Vector2 = town.player.position

	# --- PAGE 1: STATUS ---
	hud.open_menu_tab("status")
	await _wait_frames(6)
	_audit_layout(menu._frame, "1280x720 Status")
	await _capture("p0_01_status_720p.webp")
	var xu_btn := _find_button_by_prefix(menu._body_host, "许褚")
	_check(xu_btn != null, "Status: vertical party roster contains Xu Chu")
	if xu_btn:
		xu_btn.pressed.emit()
		await _wait_frames(4)
		_check(menu.selected_char_id == "xu_chu", "Status: clicking roster switches selected hero to Xu Chu")
	var lin_btn := _find_button_by_prefix(menu._body_host, "林青云")
	if lin_btn:
		lin_btn.pressed.emit()
		await _wait_frames(4)

	# Test Codex companion modal + layered right-click return (does NOT close GameMenuModal!)
	var codex_btn := _find_button_by_prefix(menu._body_host, "寻英志")
	_check(codex_btn != null, "Status: has Codex entry button")
	if codex_btn:
		codex_btn.pressed.emit()
		await _wait_frames(6)
		_check(is_instance_valid(Preferences.overlay), "Codex: opens cleanly over menu")
		await _capture("p0_08_codex_720p.webp")
		_send_mouse_click(Vector2(640, 360), MOUSE_BUTTON_RIGHT, true)
		await _wait_frames(4)
		_check(not is_instance_valid(Preferences.overlay) and menu.visible,
			"Codex: right-click closes Codex only and returns to GameMenuModal")

	# --- PAGE 2: SKILLS (Star Chart) ---
	menu.switch_tab("skills")
	await _wait_frames(6)
	_audit_layout(menu._frame, "1280x720 Skills")
	_check(menu._chart != null, "Skills: MartialChart mounted")
	await _capture("p0_02_skills_720p.webp")

	# Verify 4 states exist (switch briefly to Xu Chu to verify restricted nodes too!)
	menu.select_character("xu_chu")
	menu.rebuild()
	await _wait_frames(4)
	var has_restricted := false
	for st_val in menu._chart.statuses.values():
		if st_val == "restricted":
			has_restricted = true
			break
	_check(has_restricted, "Skills: historical hero (Xu Chu) shows restricted nodes")

	# Switch back to Lin Qingyun for zoom/pan, anti-spoiler, disabled-button & real JP learning
	menu.select_character("lin_qingyun")
	menu.rebuild()
	await _wait_frames(4)
	var z_before := menu._chart.zoom
	var wh := InputEventMouseButton.new()
	wh.button_index = MOUSE_BUTTON_WHEEL_UP
	wh.pressed = true
	wh.position = menu._chart.size * 0.5
	menu._chart._gui_input(wh)
	await _wait_frames(3)
	_check(menu._chart.zoom > z_before, "Skills: mouse wheel zooms star chart (%.2f -> %.2f)" % [z_before, menu._chart.zoom])

	# Pan drag test
	var p0 := menu._chart.size * 0.5
	var md := InputEventMouseButton.new()
	md.button_index = MOUSE_BUTTON_LEFT
	md.pressed = true
	md.position = p0
	menu._chart._gui_input(md)
	var mm := InputEventMouseMotion.new()
	mm.position = p0 + Vector2(60, 40)
	menu._chart._gui_input(mm)
	var mu := InputEventMouseButton.new()
	mu.button_index = MOUSE_BUTTON_LEFT
	mu.pressed = false
	mu.position = p0 + Vector2(60, 40)
	menu._chart._gui_input(mu)
	await _wait_frames(3)
	_check(menu._chart.offset.length() > 10.0, "Skills: left-drag pans star chart (offset=%s)" % str(menu._chart.offset))
	menu._chart.reset_view()

	# Anti-spoiler check on hidden secret art star_reversal_blade
	menu._on_chart_node_clicked("star_reversal_blade")
	await _wait_frames(3)
	_check(not _has_text(menu._details, "三碑") and not _has_text(menu._details, "拓片"),
		"Skills: hidden secret art does not leak unlock spoiler")
	var disabled_learn := _find_button_by_prefix(menu._details, "研习")
	_check(disabled_learn != null and disabled_learn.disabled, "Skills: locked node learn button is genuinely disabled")

	# Real JP learn + equip test on yunbu_step (learnable movement skill)
	var jp_before := int(GameState.party["lin_qingyun"]["jp"])
	menu._on_chart_node_clicked("yunbu_step")
	await _wait_frames(4)
	var learn_btn := _find_button_by_prefix(menu._details, "研习")
	_check(learn_btn != null and not learn_btn.disabled, "Skills: learnable node 'yunbu_step' has enabled learn button")
	if learn_btn and not learn_btn.disabled:
		learn_btn.pressed.emit()
		await _wait_frames(4)
		_check("yunbu_step" in GameState.party["lin_qingyun"]["learned_skills"] and int(GameState.party["lin_qingyun"]["jp"]) < jp_before,
			"Skills: learning 'yunbu_step' consumes real JP and unlocks skill")
		var eq_sk_btn := _find_button_by_prefix(menu._details, "装配此技")
		if eq_sk_btn:
			eq_sk_btn.pressed.emit()
			await _wait_frames(4)
			_check(GameState.party["lin_qingyun"]["equipped_movement"] == "yunbu_step",
				"Skills: equipping learned movement skill updates GameState")

	# --- PAGE 3: EQUIPMENT (Paper Doll) ---
	menu.switch_tab("equip")
	await _wait_frames(6)
	_audit_layout(menu._frame, "1280x720 Equipment")
	await _capture("p0_03_equip_720p.webp")

	# Test restricted exclusive weapon (qinglong_guandao belongs to guanyu, NOT lin_qingyun)
	var restricted_cell := menu._body_host.find_child("BagSlot_qinglong_guandao", true, false) as Button
	_check(restricted_cell != null, "Equip: shows incompatible hero-exclusive gear in grid for transparency")
	if restricted_cell:
		restricted_cell.pressed.emit()
		await _wait_frames(4)
		var eq_btn_r := _find_button_by_prefix(menu._body_host, "给林青云换上")
		_check(eq_btn_r != null and eq_btn_r.disabled and _has_text(menu._body_host, "专属"),
			"Equip: incompatible gear disables equip button and explains restriction")

	# Equip real compatible armor (xuantie_chainmail) and verify stat & bag count refresh
	var def_before := int(GameState.get_effective_stats("lin_qingyun")["def"])
	var armor_cnt_before := GameState.get_item_count("xuantie_chainmail")
	var armor_cell := menu._body_host.find_child("BagSlot_xuantie_chainmail", true, false) as Button
	_check(armor_cell != null, "Equip: compatible armor present in bag grid")
	if armor_cell:
		armor_cell.pressed.emit()
		await _wait_frames(4)
		var eq_b := _find_button_by_prefix(menu._body_host, "给林青云换上")
		if eq_b and not eq_b.disabled:
			eq_b.pressed.emit()
			await _wait_frames(4)
			var def_after := int(GameState.get_effective_stats("lin_qingyun")["def"])
			_check(GameState.party["lin_qingyun"]["armor"] == "xuantie_chainmail" and def_after > def_before and GameState.get_item_count("xuantie_chainmail") == armor_cnt_before - 1,
				"Equip: equipping armor refreshes stats (DEF %d->%d) and bag count" % [def_before, def_after])
			# Unequip armor back to bag
			var uneq_b := _find_button_by_prefix(menu._body_host, "卸下放回行囊")
			_check(uneq_b != null and not uneq_b.disabled, "Equip: worn armor can be unequipped")
			if uneq_b:
				uneq_b.pressed.emit()
				await _wait_frames(4)
				_check(GameState.party["lin_qingyun"]["armor"] == "" and GameState.get_item_count("xuantie_chainmail") == armor_cnt_before,
					"Equip: unequipping armor returns item to bag and restores state")

	# --- PAGE 4: ITEMS (Interactive Satchel Grid) ---
	menu.switch_tab("items")
	await _wait_frames(6)
	_audit_layout(menu._frame, "1280x720 Items")
	var inv_grid := menu._body_host.find_child("InventoryGrid", true, false) as GridContainer
	_check(inv_grid != null and inv_grid.columns >= 6, "Items: real GridContainer with >= 6 columns (%d)" % (inv_grid.columns if inv_grid else 0))
	if inv_grid:
		var cells_ok := true
		for ch in inv_grid.get_children():
			if ch is Button and String(ch.name).begins_with("BagSlot_"):
				var cr: Rect2 = (ch as Control).get_global_rect()
				for sub in ch.get_children():
					if sub is Control:
						var sr: Rect2 = (sub as Control).get_global_rect()
						if sr.position.x < cr.position.x - 1.0 or sr.position.y < cr.position.y - 1.0 or sr.end.x > cr.end.x + 1.0 or sr.end.y > cr.end.y + 1.0:
							cells_ok = false
		_check(cells_ok, "Items: every grid cell badge/count/tag stays strictly inside its own cell bounds")
	await _capture("p0_04_bag_720p.webp")

	# Injure Lin Qingyun and use real consumable from grid + right panel
	GameState.party["lin_qingyun"]["hp"] = 70
	var balm_cnt_before := GameState.get_item_count("jinchuang_balm")
	var balm_cell := menu._body_host.find_child("BagSlot_jinchuang_balm", true, false) as Button
	_check(balm_cell != null, "Items: jinchuang_balm exists as independent clickable grid slot")
	if balm_cell:
		balm_cell.pressed.emit()
		await _wait_frames(4)
		var use_btn := _find_button_by_prefix(menu._body_host, "林青云 · 服用")
		_check(use_btn != null and not use_btn.disabled, "Items: consumable shows live heal target button")
		if use_btn:
			use_btn.pressed.emit()
			await _wait_frames(4)
			_check(int(GameState.party["lin_qingyun"]["hp"]) > 70 and GameState.get_item_count("jinchuang_balm") == balm_cnt_before - 1,
				"Items: using jinchuang_balm heals HP and decrements stack count")

	# Quest item anti-misuse check
	var quest_cat := _find_button_by_prefix(menu._body_host, "书卷·凭证")
	if quest_cat:
		quest_cat.pressed.emit()
		await _wait_frames(4)
		var shard_cell := menu._body_host.find_child("BagSlot_armillary_shard", true, false) as Button
		_check(shard_cell != null, "Items: quest category shows armillary_shard slot")
		if shard_cell:
			shard_cell.pressed.emit()
			await _wait_frames(4)
			_check(_find_button_by_prefix(menu._body_host, "服用") == null and _has_text(menu._body_host, "防误用"),
				"Items: quest item cannot be misused and displays protection notice")

	# --- PAGE 5: PARTY (Vertical Roster & Squad Swap) ---
	menu.switch_tab("party")
	await _wait_frames(6)
	_audit_layout(menu._frame, "1280x720 Party")
	await _capture("p0_05_party_720p.webp")
	_check(not _has_text(menu._body_host, "赵云") and not _has_text(menu._body_host, "甘宁") and not _has_text(menu._body_host, "吕蒙"),
		"Party: does not leak unrecruited hero names/spoilers")
	# Swap guanyu to reserve, then lusu to active squad
	var gy_row := _find_button_by_prefix(menu._body_host, "关羽")
	if gy_row:
		gy_row.pressed.emit()
		await _wait_frames(4)
		var bench_btn := _find_button_by_prefix(menu._body_host, "转为休整待命")
		if bench_btn:
			bench_btn.pressed.emit()
			await _wait_frames(4)
			_check(not GameState.is_in_battle_squad("guanyu"), "Party: moving Guan Yu to reserve updates battle squad")
	var ls_row := _find_button_by_prefix(menu._body_host, "鲁肃")
	if ls_row:
		ls_row.pressed.emit()
		await _wait_frames(4)
		var active_btn := _find_button_by_prefix(menu._body_host, "调入出战阵容")
		if active_btn:
			active_btn.pressed.emit()
			await _wait_frames(4)
			_check(GameState.is_in_battle_squad("lusu"), "Party: promoting Lu Su to active squad updates battle squad")

	# --- PAGE 6: JOURNAL (By Status, Non-Spoiler Parchment) ---
	menu.switch_tab("journal")
	await _wait_frames(6)
	_audit_layout(menu._frame, "1280x720 Journal")
	await _capture("p0_06_journal_720p.webp")
	_check(_has_text(menu._body_host, "古渡护粮"), "Journal: current tab shows active main quest")
	var done_tab := _find_button_by_prefix(menu._body_host, "已完成")
	if done_tab:
		done_tab.pressed.emit()
		await _wait_frames(4)
		_check(_has_text(menu._body_host, "云谷初醒"), "Journal: done tab shows completed quest")
	var fail_tab := _find_button_by_prefix(menu._body_host, "已失败")
	if fail_tab:
		fail_tab.pressed.emit()
		await _wait_frames(4)
		_check(_has_text(menu._body_host, "五碗 · 水边木签"), "Journal: failed tab shows real failed quest")
	var ledger_tab := _find_button_by_prefix(menu._body_host, "行迹账")
	if ledger_tab:
		ledger_tab.pressed.emit()
		await _wait_frames(4)
		_check(_has_text(menu._body_host, "周伯"), "Journal: behavior ledger displays real witnessed entries")
	var cur_tab := _find_button_by_prefix(menu._body_host, "进行中")
	if cur_tab:
		cur_tab.pressed.emit()
		await _wait_frames(4)

	# --- PAGE 7: SYSTEM (R70 Audio, Display, Keybinds, Save/Load) ---
	menu.switch_tab("system")
	await _wait_frames(6)
	_audit_layout(menu._frame, "1280x720 System SaveLoad")
	# Real manual save to slot 1
	var save_btn := _find_button_by_prefix(menu._body_host, "存入此档")
	if save_btn == null:
		save_btn = _find_button_by_prefix(menu._body_host, "覆盖此档")
	_check(save_btn != null and not save_btn.disabled, "System: manual save button available")
	if save_btn:
		save_btn.pressed.emit()
		await _wait_frames(4)
		var slot1_saved := false
		for sm in GameState.get_all_slots_metadata():
			if int(sm.get("slot", -1)) == 1 and bool(sm.get("exists", false)):
				slot1_saved = true
				break
		_check(slot1_saved, "System: manual save writes slot 1 cleanly")

	# R70 independent audio sliders
	var audio_tab := _find_button_by_prefix(menu._body_host, "声音设置")
	_check(audio_tab != null, "System: has real Audio category")
	if audio_tab:
		audio_tab.pressed.emit()
		await _wait_frames(4)
		await _capture("p0_07_system_audio_720p.webp")
		var s_music := menu._body_host.find_child("Volume_music", true, false) as HSlider
		var s_amb := menu._body_host.find_child("Volume_ambience", true, false) as HSlider
		var s_master := menu._body_host.find_child("Volume_master", true, false) as HSlider
		_check(s_music != null and s_amb != null and s_master != null, "System: all R70 audio sliders exist")
		if s_music and s_amb:
			s_music.value = 40
			s_amb.value = 85
			await _wait_frames(3)
			var score_idx := AudioServer.get_bus_index("Score")
			var amb_idx := AudioServer.get_bus_index("Ambience")
			_check(is_equal_approx(AudioServer.get_bus_volume_db(score_idx), linear_to_db(0.40)) and is_equal_approx(AudioServer.get_bus_volume_db(amb_idx), linear_to_db(0.85)),
				"System: R70 music & ambience sliders control independent AudioServer buses")

	# Keybind recording + Esc cancels recording WITHOUT closing GameMenuModal!
	var ctrl_tab := _find_button_by_prefix(menu._body_host, "操作键位")
	if ctrl_tab:
		ctrl_tab.pressed.emit()
		await _wait_frames(4)
		var bind_btn := _find_button_by_prefix(menu._body_host, "W")
		if bind_btn:
			bind_btn.pressed.emit()
			await _wait_frames(3)
			_send_key(KEY_ESCAPE)
			await _wait_frames(4)
			_check(menu.visible and menu._recording_key == "",
				"System: Esc during keybind capture cancels capture without closing menu")

	# --- STANDALONE SETTINGS PANEL CHECK (used from Title Screen) ---
	menu.close_menu()
	await _wait_frames(4)
	Preferences.open_panel("settings_panel", "lin_qingyun")
	await _wait_frames(6)
	_check(is_instance_valid(Preferences.overlay), "Standalone settings_panel opens cleanly")
	if is_instance_valid(Preferences.overlay):
		var snd_btn := _find_button_by_prefix(Preferences.overlay, "声音")
		if snd_btn:
			snd_btn.pressed.emit()
			await _wait_frames(4)
			_check(Preferences.overlay.find_child("Volume_ambience", true, false) is HSlider,
				"Standalone settings_panel keeps R70 Volume_ambience slider")
		await _capture("p0_09_standalone_settings_720p.webp")
		Preferences.close_panel()
		await _wait_frames(4)

	# --- NON-CLICK-THROUGH & LAYERED RETURN VERIFICATION ---
	hud.open_menu_tab("status")
	await _wait_frames(4)
	_send_mouse_click(Vector2(640, 360), MOUSE_BUTTON_LEFT, true)
	await _wait_frames(4)
	_send_mouse_click(Vector2(640, 360), MOUSE_BUTTON_RIGHT, true)
	await _wait_frames(6)
	_check(not menu.visible, "Right-click closes GameMenuModal cleanly")
	await _wait_frames(12)
	_check(town.player.position.distance_to(player_pos_before) < 2.0,
		"Closing/clicking menu never leaks click-through movement to world scene")

	# --- 1920x1080 RESOLUTION & SCALING CHECK ---
	if DisplayServer.get_name() != "headless":
		get_window().size = Vector2i(1920, 1080)
		await _wait_frames(10)
		for pair in [
			["status", "p0_10_status_1080p.webp"],
			["skills", "p0_11_skills_1080p.webp"],
			["equip", "p0_12_equip_1080p.webp"],
			["items", "p0_13_bag_1080p.webp"],
			["party", "p0_14_party_1080p.webp"],
			["journal", "p0_15_journal_1080p.webp"],
			["system", "p0_16_system_1080p.webp"]
		]:
			hud.open_menu_tab(pair[0])
			if pair[0] == "system":
				menu._system_cat = "audio"
				menu.rebuild()
			await _wait_frames(6)
			_audit_layout(menu._frame, "1920x1080 " + pair[0])
			await _capture(pair[1])
		menu.close_menu()

	print("P0_UI_VERIFY SUMMARY: passed=%d failed=%d" % [_passed, _failed])
	if _failed == 0:
		print("P0_UI PASS")
		get_tree().quit(0)
	else:
		printerr("P0_UI FAIL")
		get_tree().quit(1)
