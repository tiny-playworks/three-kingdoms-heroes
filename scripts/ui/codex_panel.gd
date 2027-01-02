extends "res://scripts/ui/folio_panel.gd"

const Library := preload("res://scripts/systems/encyclopedia.gd")
var index := {}
var history := {}
var current := ""
var volume := 0
var results: Array = []
var volumes: Array[Button] = []
var directory: VBoxContainer
var article: VBoxContainer
var _dir_scroll: ScrollContainer
var _art_scroll: ScrollContainer
var _back_btn: Button
var _back_stack: Array[Dictionary] = []
var search: LineEdit
var page_num: Label
var recent := false
var starred := false
var listed_query := ""

func build(person: String, topic: String) -> void:
	var on_road := not person.is_empty()
	index = Library.known(on_road)
	history = {"reads": {}, "recent": [], "stars": []}
	if on_road:
		var saved = GameState.world_flags.get("reading", null)
		if typeof(saved) == TYPE_DICTIONARY:
			history = saved
		if not history.has("reads") or typeof(history["reads"]) != TYPE_DICTIONARY:
			history["reads"] = {}
		if not history.has("recent") or typeof(history["recent"]) != TYPE_ARRAY:
			history["recent"] = []
		if not history.has("stars") or typeof(history["stars"]) != TYPE_ARRAY:
			history["stars"] = []
		GameState.world_flags.reading = history
	var head := frame("乱纪寻英志", Rect2(44, 28, 1192, 664))
	search = LineEdit.new()
	search.custom_minimum_size = Vector2(268, 34)
	search.placeholder_text = "查已知篇目 · 空格分词"
	search.add_theme_font_size_override("font_size", 15)
	search.add_theme_color_override("font_color", UITheme.COL_SILK_BRIGHT)
	search.add_theme_color_override("font_placeholder_color", UITheme.COL_SILK_DIM)
	search.add_theme_stylebox_override("normal", UITheme.make_ink_panel(Color("141d1bf0"), Color(UITheme.COL_BRONZE, 0.72), 10, 4, 1))
	search.clear_button_enabled = true
	search.text_submitted.connect(func(_text: String): search.release_focus())
	head.add_child(search)
	head.move_child(search, 1)
	head.move_child(button(head, "最近", _special.bind(false), 78), 2)
	head.move_child(button(head, "收藏", _special.bind(true), 78), 3)

	var tabs := row(page, 5)
	var names: Array = Library.load_catalog().volumes
	for i in names.size():
		var tab := button(tabs, names[i], _volume.bind(i))
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		volumes.append(tab)

	var pages := row(page, 10)
	pages.size_flags_vertical = SIZE_EXPAND_FILL
	var left := dark_panel(pages, false, 10, 10)
	left.get_parent().custom_minimum_size.x = 264
	var dir_lbl := label(left, "目　录", 18, "d4ba7e")
	dir_lbl.add_theme_font_override("font", UITheme.get_title_font())
	directory = _column(left)
	_dir_scroll = directory.get_parent() as ScrollContainer

	var right := paper(pages)
	article = _column(right)
	_art_scroll = article.get_parent() as ScrollContainer
	var foot := row(right)
	button(foot, "上一页", _turn.bind(-1), 104)
	_back_btn = button(foot, "返回上篇", _go_back, 104)
	_back_btn.disabled = true
	page_num = label(foot, "", 15, "4d3a27")
	page_num.size_flags_horizontal = SIZE_EXPAND_FILL
	page_num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button(foot, "下一页", _turn.bind(1), 104)
	_volume(int(index[topic].volume) if index.has(topic) else 0, topic)

func _column(parent: Node) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 6)
	scroll.add_child(column)
	return column

func _normalized_query() -> String:
	return search.text.replace("　", " ").replace("\t", " ").strip_edges()

func _special(faves: bool) -> void:
	recent = not faves
	starred = faves
	search.clear()
	search.release_focus()
	_list()

func _volume(number: int, target := "") -> void:
	recent = false
	starred = false
	volume = number
	search.clear()
	search.release_focus()
	_list(target)

func _process(_delta: float) -> void:
	# IME commits can update the text directly without a key notification.
	if is_instance_valid(search) and search.text != listed_query:
		_list()

func _list(target := "") -> void:
	listed_query = search.text
	var query := _normalized_query()
	for i in volumes.size():
		var b := volumes[i]
		UITheme.style_nav_tab(b, i == volume and not (recent or starred or not query.is_empty()))
	results.clear()
	var order: Array = Library.search(index, query) if query != "" else (history.recent if recent else (history.stars if starred else index.keys()))
	for id in order:
		if not index.has(id):
			continue
		var entry: Dictionary = index[id]
		if query == "" and not recent and not starred and entry.volume != volume:
			continue
		results.append(id)
	_select(target if target in results else ("" if results.is_empty() else results[0]))

func _turn(delta: int) -> void:
	search.release_focus()
	if not results.is_empty():
		_select(results[posmod(results.find(current) + delta, results.size())])

func _star() -> void:
	if current in history.stars:
		history.stars.erase(current)
	else:
		history.stars.append(current)
	if starred and _normalized_query().is_empty():
		_list(current)
	else:
		_select(current)

func _follow_link(destination: int, other: String) -> void:
	if not current.is_empty() and current != other:
		_back_stack.append({"id": current, "volume": volume, "recent": recent, "starred": starred,
			"query": search.text, "scroll": _art_scroll.scroll_vertical, "directory": _dir_scroll.scroll_vertical})
		if _back_stack.size() > 24:
			_back_stack.pop_front()
	_volume(destination, other)

func _go_back() -> void:
	while not _back_stack.is_empty():
		var prev: Dictionary = _back_stack.pop_back()
		if index.has(prev.id):
			volume = prev.volume
			recent = prev.recent
			starred = prev.starred
			search.text = prev.query
			search.release_focus()
			_list(prev.id)
			_art_scroll.set_deferred("scroll_vertical", prev.scroll)
			_dir_scroll.set_deferred("scroll_vertical", prev.directory)
			return
	if is_instance_valid(_back_btn):
		_back_btn.disabled = true

func _select(id: String) -> void:
	var prev_dir_scroll := _dir_scroll.scroll_vertical if is_instance_valid(_dir_scroll) else 0
	current = id
	clear(article)
	clear(directory)
	if is_instance_valid(_art_scroll):
		_art_scroll.scroll_vertical = 0
	if is_instance_valid(_back_btn):
		_back_btn.disabled = _back_stack.is_empty()
	if id == "":
		page_num.text = ""
		_paragraph("已知条目中没有相符的记载。" if not _normalized_query().is_empty() else "卷中尚无记录。", 20)
		return
	var entry: Dictionary = index[id]
	history.reads[id] = int(entry.get("version", 1))
	history.recent.erase(id)
	history.recent.push_front(id)
	if history.recent.size() > 14:
		history.recent.pop_back()
	var active_btn: Button = null
	for key in results:
		var mark := "  " if history.reads.get(key, 0) == index[key].get("version", 1) else "· "
		var b := button(directory, mark + index[key].title, _select.bind(key), 0, key == id)
		b.clip_text = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		UITheme.style_side_category(b, key == id)
		if key == id:
			active_btn = b
	if is_instance_valid(_dir_scroll):
		_dir_scroll.set_deferred("scroll_vertical", prev_dir_scroll)
		if active_btn != null:
			call_deferred("_ensure_dir_visible", active_btn)
	page_num.text = "%s　%d / %d" % [Library.load_catalog().volumes[int(entry.volume)], results.find(id) + 1, results.size()]
	var header := row(article, 14)
	if entry.has("item"):
		header.add_child(HanIconBadge.for_item(DataRegistry.get_item(entry.item), 76))
	elif entry.has("portrait") and ResourceLoader.exists(entry.portrait):
		var pic := TextureRect.new()
		pic.texture = load(entry.portrait)
		pic.custom_minimum_size = Vector2(88, 88)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		header.add_child(pic)
	var title := label(header, entry.title, 28, "5e2418")
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.add_theme_font_override("font", UITheme.get_title_font())
	button(header, "取消收藏" if id in history.stars else "收入收藏", _star, 108, id in history.stars)
	var sep := HSeparator.new()
	sep.add_theme_stylebox_override("separator", UITheme.make_ink_rule(false))
	article.add_child(sep)
	if entry.get("history", "") != "":
		_heading("史料记载")
		_paragraph(entry.history)
	_heading("行旅须知" if int(entry.volume) in [0, 4, 5] and not entry.has("discovery") else "本作设定")
	for words in entry.body.split("\n"):
		_paragraph(words)
	if entry.get("source", "") != "":
		_paragraph("出处　" + entry.source, 15, "624a33")
	if not entry.links.is_empty():
		_heading("另卷与相关条目")
		var links := HFlowContainer.new()
		links.add_theme_constant_override("h_separation", 6)
		links.add_theme_constant_override("v_separation", 6)
		article.add_child(links)
		for other in entry.links:
			var destination := int(index[other].volume)
			var prefix := "" if destination == entry.volume else str(Library.load_catalog().volumes[destination]) + " · "
			button(links, prefix + index[other].title, _follow_link.bind(destination, other))

func _ensure_dir_visible(btn: Button) -> void:
	if is_instance_valid(_dir_scroll) and is_instance_valid(btn) and _dir_scroll.is_ancestor_of(btn):
		_dir_scroll.ensure_control_visible(btn)

func _heading(words: String) -> void:
	var h := label(article, words, 18, "1e5648")
	h.add_theme_font_override("font", UITheme.get_title_font())

func _paragraph(words: String, px := 17, tint := "241b13") -> void:
	var p := label(article, words, px, tint)
	p.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.add_theme_constant_override("line_spacing", 6)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and not search.has_focus():
		if event.keycode == Preferences.keys.book:
			get_viewport().set_input_as_handled()
			Preferences.close_panel()
			return
		if event.keycode in [KEY_LEFT, KEY_RIGHT]:
			_turn(1 if event.keycode == KEY_RIGHT else -1)
			get_viewport().set_input_as_handled()
			return
		if event.keycode in [KEY_UP, KEY_DOWN, KEY_PAGEUP, KEY_PAGEDOWN] and is_instance_valid(_art_scroll):
			var step := 220 if event.keycode in [KEY_PAGEUP, KEY_PAGEDOWN] else 64
			var delta := -step if event.keycode in [KEY_UP, KEY_PAGEUP] else step
			_art_scroll.scroll_vertical = maxi(0, _art_scroll.scroll_vertical + delta)
			get_viewport().set_input_as_handled()
			return
	super._input(event)
