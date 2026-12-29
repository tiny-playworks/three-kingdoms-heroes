extends SceneTree

# Offline slicing notes for the approved tiles only. No frame is reflected.
# Run with --headless --script tools/import_r58_dawn.gd
const ROOT := "res://art_reference/r58_dawn/"
const OUT := "res://assets/art_han25d/"
const TILE := 256
const SOLE := 238
const GRIDS := {
	"spearFix":[3,1], "diag":[4,3], "diag2":[4,3], "card":[4,3], "step":[4,2],
	"shot":[4,4], "shot2":[4,2], "aim":[4,2], "back":[3,2], "hit":[4,3], "ford":[3,2], "pass":[3,2]
}
const DIRECTIONS := ["SE","SW","NE","NW","E","W","S","N"]
var sources := {}
var atlas := Image.create_empty(TILE * 8, TILE * 8, false, Image.FORMAT_RGBA8)
var sheet := Image.create_empty(TILE * 8, TILE * 8, false, Image.FORMAT_RGBA8)

func cut(src: String, index: int, height: int) -> Image:
	if not sources.has(src):
		sources[src] = Image.load_from_file(ROOT + src + ".png")
	var im: Image = sources[src]
	var cols: int = GRIDS.get(src,[4,3])[0]
	var rows: int = GRIDS.get(src,[4,3])[1]
	var col := index % cols
	@warning_ignore("integer_division")
	var row := index / cols
	var cell := Vector2(im.get_size()) / Vector2(cols, rows)
	var lo := Vector2i((cell * Vector2(col,row)).round())
	var hi := Vector2i((cell * Vector2(col+1,row+1)).round())
	# Hand-selected clear seams where the generated layout departed from the grid.
	if src == "saberStrike":
		lo.y = [0,450,837][row]
		hi.y = [450,837,1254][row]
	if src == "ford":
		lo.y = [0,530][row]
		hi.y = [530,1024][row]
		lo.x = [0,510,1050][col]
		hi.x = [510,1050,1536][col]
	if src == "aim":
		lo.y = [0,434][row]
		hi.y = [434,887][row]
	if src == "back":
		lo.y = [0,500][row]
		hi.y = [500,1024][row]
	var tile := im.get_region(Rect2i(lo,hi-lo))
	# Ignore sub-visible alpha dust when measuring silhouette bounds.
	var bounds := Rect2i()
	for y in tile.get_height():
		for x in tile.get_width():
			if tile.get_pixel(x,y).a > 0.34:
				bounds = bounds.expand(Vector2i(x,y)) if bounds.has_area() else Rect2i(x,y,1,1)
	assert(bounds.has_area())
	if bounds.position.y <= 1 or tile.get_height()-bounds.end.y <= 2:
		print("check margin ",src, " ",index," ", bounds, " / ",tile.get_size())
	tile = tile.get_region(bounds.grow(3))
	tile.fix_alpha_edges()
	tile.resize(roundi(height*float(tile.get_width())/tile.get_height()),height,Image.INTERPOLATE_LANCZOS)
	return tile

# The horizontal anchor is the center of the boots, not the bow or quiver.
func put(dst: Vector2i, src: String, i: int, h := 222, axis := -1.0) -> void:
	var tile := cut(src,i,h)
	var left := tile.get_width()
	var right := 0
	for y in range(roundi(h * 0.82),h):
		for x in tile.get_width():
			if tile.get_pixel(x,y).a > 0.45:
				left = mini(left,x)
				right = maxi(right,x)
	var foot := roundi((left+right)*0.5 if axis < 0 else axis*tile.get_width())
	var size := TILE if atlas.get_width()==2048 else 384
	var at := Vector2i(roundi(size*0.5)-foot,SOLE-h)
	assert(at.x >= 2 and at.x+tile.get_width() <= size-2,src+" "+str(i))
	at += dst*size
	atlas.blit_rect(tile,Rect2i(Vector2i.ZERO,tile.get_size()),at)
	sheet.blend_rect(tile,Rect2i(Vector2i.ZERO,tile.get_size()),at)

func _initialize() -> void:
	sheet.fill(Color("dbc6a1"))
	for i in DIRECTIONS.size():
		sheet.fill_rect(Rect2i(i*TILE+127,0,1,TILE*8),Color("ab9376"))
		sheet.fill_rect(Rect2i(0,i*TILE+SOLE,TILE*8,1),Color("a65a49"))
	# Rows 0-2: standing, first stride, second stride. Profiles have a passing pose too.
	for i in [0,1,3]:
		put(Vector2i(i,0),"diag",i)
		put(Vector2i(i,1),"diag",4+i)
		put(Vector2i(i,2),"diag2",4+i,220,0.56 if i==0 else 0.45)
	put(Vector2i(2,6),"pass",0,219)
	put(Vector2i(6,7),"pass",1,219)
	put(Vector2i(7,7),"pass",2,219)
	put(Vector2i(2,0),"back",0)
	put(Vector2i(2,1),"back",1,221,0.50)
	put(Vector2i(2,2),"back",2,220,0.46)
	for i in 2:
		put(Vector2i(i+4,0),"step",i*4)
		put(Vector2i(i+4,1),"step",i*4+1,219)
		put(Vector2i(i+4,2),"step",i*4+3,219)
		put(Vector2i(i+4,7),"step",i*4+2,221)
		for j in 3:
			put(Vector2i(i+6,j),"card",i+2+4*j,222)
	# Columns 0-3: nock, draw, release, lower. Feet remain in place across impact.
	for j in 4:
		put(Vector2i(0,3+j),"shot",j)
		put(Vector2i(1,3+j),"aim",j,205)
		if j < 3:
			put(Vector2i(2,3+j),"back",3+j,222 if j==0 else 229)
		put(Vector2i(3,3+j),"shot",12+j)
		put(Vector2i(4,3+j),"shot2",4+j)
		put(Vector2i(5,3+j),"shot2",j)
		put(Vector2i(j,7),"hit",j,216)
		put(Vector2i(6,3+j),"hit",4+j,211)
		put(Vector2i(7,3+j),"hit",8+j,201)
	assert(atlas.save_webp(OUT+"chars/lin_qingyun/bow.webp")==OK)
	sheet.resize(1280,1280)
	sheet.save_webp("res://.godot/r58-dawn/bow_review.webp",false,0.95)
	var props := ["seat","support","buckle","rein","lift","chock"]
	for i in props.size():
		var tile := cut("ford",i,[168,184,140,190,215,46][i])
		print(props[i]," ",tile.get_size())
		assert(tile.save_webp(OUT+"props/ford_"+props[i]+".webp")==OK)
	_melee("spear","spearThrust")
	_melee("saber","saberStrike")
	_melee("hammer","")
	quit()

func _melee(arm: String, action: String) -> void:
	atlas = Image.create_empty(3072,1920,false,Image.FORMAT_RGBA8)
	sheet = Image.create_empty(3072,1920,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("dbc6a1"))
	for i in (4 if action.is_empty() else 8):
		for j in 3:
			if arm=="spear" and i==3:
				put(Vector2i(i,j),"spearFix",j,235)
			else:
				put(Vector2i(i,j),arm+("Diag" if i<4 else "Card"),j*4+i%4,235 if arm=="spear" else 221)
			if i<4 and not action.is_empty():
				put(Vector2i(j*4%8+i,3+floori(j/2.0)),action,j*4+i,206 if arm=="spear" else [230,202,210][j])
	if action.is_empty():
		atlas.crop(3072,1152)
	assert(atlas.save_webp(OUT+"chars/lin_qingyun/"+arm+".webp")==OK)
	sheet.resize(1080,675)
	sheet.save_webp("res://.godot/r58-dawn/"+arm+"_review.webp",false,0.92)
