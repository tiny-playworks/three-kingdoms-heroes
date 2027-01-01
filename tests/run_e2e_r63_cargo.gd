extends "res://tests/run_e2e_r62_adventure.gd"

# Title -> real peace run -> slot 1. Branches read the same untouched manual
# save. Each --cold process reads the auto checkpoint from its preceding run.
const Cargo := preload("res://scripts/world/huaiyin_cargo.gd")
const GOODS := "trade_runan_herbs"

func _ready() -> void:
	tree = get_tree()
	process_mode = Node.PROCESS_MODE_ALWAYS
	folder = OS.get_environment("APPDATA").simplify_path()
	phase = args[-1] if not args.is_empty() else ""
	if not folder.begins_with(ProjectSettings.globalize_path("res://.godot/r63/")) or not folder.ends_with("/r63-verify") or "--r63-verify" not in args or DisplayServer.get_name() == "headless" or AudioServer.get_driver_name() != "Dummy" or phase not in ["--start","--air","--air-cold","--ship","--ship-cold"]:
		tree.quit(2)
		return
	for key in ["HOME","LOCALAPPDATA","USERPROFILE","TMP","TEMP"]:
		if OS.get_environment(key).simplify_path() != folder:
			tree.quit(2)
			return
	get_window().unfocusable = true
	GameState.save_dir_override = folder + "/cargo"
	Preferences.path = folder + "/cargo.cfg"
	AudioManager.effect_started.connect(_effect)
	_run.call_deferred()

func _hit_point_for(id: String) -> Vector2:
	if id in ["cargo_coil","cargo_lid"]:
		var sp: Sprite2D = tree.current_scene._cargo
		return sp.to_global(sp.offset + (Vector2(175,195) if id == "cargo_coil" else Vector2(75,78)))
	return super._hit_point_for(id)

func _views(label: String) -> void:
	for size in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(2560,1440)]:
		get_window().size = size
		await _frames(10)
		await _snap(label)
	get_window().size = Vector2i(1280,720)
	await _frames(12)

func _run() -> void:
	reparent(tree.root)
	await _frames(24)
	match phase:
		"--start":
			await _peace(false)
			await _check(not Journal.entries().has("cargo"), "report does not enroll player")
			await _save(1)
		"--air", "--ship":
			await _load(TOWN)
			await _check(not Cargo.finished() and not Ledger.has_event(Cargo.LESSON), "clean manual fork")
			if phase == "--air":
				await _air()
			else:
				await _ship()
		"--air-cold", "--ship-cold":
			await _load(TOWN, 0)
			var air := phase == "--air-cold"
			await _check(Ledger.has_event(Cargo.AIR) == air and Ledger.has_event(Cargo.SHIP) != air and Journal.entries().cargo.state == "done", "cold exclusive outcome")
			await _check(GameState.get_item_count(GOODS) == (3 if air else 0), "cold inventory")
			await _cargo_revisit(air)
			await _book(air)
	_account(phase)
	print("R63 PASS ",phase," checks=",checks_passed)
	await AudioManager.quit_game()

func _report_in_town() -> void:
	await _click_talk_or_use("cargo_lid","inspect")
	await _check("点名" in tree.current_scene.dialogue._text_label.text and not tree.current_scene.dialogue._waiting_choice,"no work before roll call")
	await _close_lines()
	await _check(not Journal.entries().has("cargo"),"inspection leaves no ledger")
	await super._report_in_town()

func _air() -> void:
	await _click_talk_or_use("herb_spot_east","inspect")
	await _right()
	await _views("east")
	await _act("herb_spot_east","herb_pick_clean_herb_spot_east","inspect")
	await _snap("cut")
	var herb := str(Journal.entries().herb_weigh)
	await _check("罗婆婆" not in herb and "36" not in herb and "陶青" not in herb,"no unseen buyer or payout")
	await _click_talk_or_use("cargo_coil","inspect")
	await _right()
	await _check(not Journal.entries().has("cargo"),"cancel before touching rope")
	await _check(tree.current_scene._nearby_action().get("id","") == "cargo_coil", "keyboard and mouse target same rope")
	await _key(KEY_E)
	await _check(tree.current_scene.dialogue.is_open() and "cargo_pull" in str(tree.current_scene.dialogue._lines), "E reopens rope")
	await _right()
	await _act("cargo_coil","cargo_pull","inspect")
	await _check(Ledger.has_negative("cargo") and not Cargo.finished(), "failed pull can resume")
	await _act("cargo_lid","cargo_brace","inspect")
	await _click_talk_or_use("cargo_coil","inspect")
	await _snap("choice")
	await _right()
	await _check(Ledger.has_event(Cargo.BRACE) and not Cargo.finished(), "defer after bracing")
	await _click_portal("enter_forge","huaiyin_forge_interior")
	await _click_portal("exit_forge",TOWN)
	await _act("cargo_coil","cargo_air","inspect")
	await _snap("vented")
	await _act("porter","audit_ask_porter")
	await _check(not Journal.entries().has("ledger_audit"),"reverse evidence stays in biography")
	await _click_talk_or_use("writer","grab_hand")
	await _choose("audit_open")
	await _choose("audit_review")
	await _choose("audit_sloppy")
	await _close_lines()
	await _click_talk_or_use("porter","grab_hand")
	await _check("cargo_buy" not in str(tree.current_scene.dialogue._lines) and "补清" in tree.current_scene.dialogue._text_label.text,"wrong account suspends service")
	await _right()
	var silver := GameState.gold
	await _act("writer","audit_mend")
	await _check(GameState.gold == silver - 6 and Ledger.has_negative("ledger_audit"),"real 6 silver repair")
	for remaining in [2,1,0]:
		await _act("porter","cargo_buy")
		await _check(TradeSystem.get_city_stock(GameState,"huaiyin") == remaining, "shared stock %d" % remaining)
	await _act("porter","cargo_buy")
	await _check(GameState.get_item_count(GOODS) == 3 and GameState.gold == silver - 6 - 126, "sold out no charge")
	await _cargo_revisit(true)

func _ship() -> void:
	await _click_talk_or_use("rope","grab_hand")
	await _right()
	await _check(not Ledger.has_event(Cargo.LESSON),"declined lesson")
	await _act("rope","cargo_lesson")
	await _click_portal("enter_shop","huaiyin_shop_interior")
	await _click_talk_or_use("merchant_chen","grab_hand")
	await _choose("wares")
	await _choose("open_trade_huaiyin")
	await _choose("trade_buy_huaiyin")
	await _right()
	await _click_portal("exit_shop",TOWN)
	await _act("cargo_coil","cargo_palm","inspect")
	await _check("阿榆" in Ledger.get_event(Cargo.BRACE).summary and not Ledger.has_event(Cargo.JAM),"lesson supplies shortcut")
	await _act("cargo_coil","cargo_ship","inspect")
	await _views("lashed")
	await _cargo_revisit(false)
	var silver := GameState.gold
	await _click_talk_or_use("ferryman","grab_hand")
	await _choose("cargo_offer")
	await _snap("price")
	await _choose("cargo_sell_" + GOODS)
	await _close_lines()
	await _check(GameState.gold == silver + 30 and GameState.get_item_count(GOODS) == 0,"real shop 42, local resale 30")
	await _click_talk_or_use("ferryman","grab_hand")
	await _choose("cargo_offer")
	await _check("cargo_sell_" not in str(tree.current_scene.dialogue._lines),"no absent goods")
	await _right()

func _cargo_revisit(air: bool) -> void:
	var event := Cargo.AIR if air else Cargo.SHIP
	var count := Ledger.all_entries().size()
	await _check(Ledger.get_event(event).witnesses == ["porter","ferryman"] and not Ledger.npc_knows("rope", event) and not Ledger.npc_knows("xu_chu", event) and not Ledger.npc_knows("watch_east", event),"actual two witnesses only")
	await _click_talk_or_use("cargo_lid","inspect")
	await _close_lines()
	await _click_talk_or_use("porter","grab_hand")
	await _check(("cargo_buy" in str(tree.current_scene.dialogue._lines)) == air,"split case only")
	await _right()
	await _click_talk_or_use("ferryman","grab_hand")
	await _check(("cargo_offer" in str(tree.current_scene.dialogue._lines)) != air,"return boat only")
	await _right()
	await _check(Ledger.all_entries().size() == count,"no re-award or repeated entry")

func _book(air: bool) -> void:
	await _key(KEY_F1)
	var book = Preferences.overlay
	await _check(is_instance_valid(book),"F1 opened")
	await _button(book.search)
	for character in "百工 申叔":
		var ev := InputEventKey.new()
		ev.unicode = character.unicode_at(0)
		ev.pressed = true
		get_viewport().push_input(ev,true)
		await _frames(3)
	await _check(book.results == ["person.ferryman"] and ("短头" if air else "扎牢") in book.index[book.current].body,"typed occupation and name")
	await _views("search")
	for b in book.article.find_children("*","Button",true,false):
		if b.text == "庄七":
			await _button(b)
			break
	await _check(book.current == "person.porter","actual linked page")
	await _button(book._back_btn)
	await _check(book.current == "person.ferryman" and book.search.text == "百工 申叔" and book.results.size() == 1,"search restored")
	for b in book.article.find_children("*","Button",true,false):
		if "买卖与行商志" in b.text:
			await _button(b)
			break
	await _check(book.current == "trade","cross-volume guide")
	await _button(book._back_btn)
	await _check(book.results == ["person.ferryman"] and book.search.text == "百工 申叔","cross-volume exact query restored")
	await _right()
	await _check(not is_instance_valid(Preferences.overlay) and not tree.current_scene.hud.is_modal_open(),"right click only closes book")
