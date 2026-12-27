extends SceneTree
func _init() -> void:
	call_deferred("_run")
func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] not in ["bowang_battle_ground","chaisang_sandbar_battle_ground"]:
		quit(1)
		return
	var img := Image.new()
	if img.load(args[1]) != OK:
		quit(1)
		return
	if absf(float(img.get_width())/img.get_height()-16.0/9.0) > 0.025:
		push_error("Source must already be 16:9")
		quit(2)
		return
	var ref := "res://art_reference/"+args[0]+"_source.webp"
	img.save_webp(ref,false,0.94)
	img.resize(1280,720,Image.INTERPOLATE_LANCZOS)
	img.save_webp("res://assets/art_han25d/scenes/"+args[0]+".webp",false,0.92)
	print("BATTLE_GROUND_IMPORT ",args[0]," ",img.get_size())
	quit(0)

