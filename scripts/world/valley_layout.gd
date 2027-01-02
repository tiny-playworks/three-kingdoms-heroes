extends RefCounted

# Screen-space anchors on the two isometric axes.
const OUTSIDE := "cloud_valley_observatory"
const AWAKEN := Vector2(3400, 1700)
const GATE := Vector2(5200, 2600)
const RETURN := Vector2(4920, 2460)
const TRAINING := Vector2(2360, 1180)
const SPHERE := Vector2(3400, 1560)
const TABLE := Vector2(3090, 1590)
const ROOMS := {
	"zuoci": {"scene":"cloud_valley_training", "title":"左慈清修屋", "name":"左慈", "at":Vector2(2490,1130),
		"door":Vector2(2240,1120), "return_at":TRAINING, "out":"SE", "inside":Vector2(720,500), "in":"NW"},
	"yuji": {"scene":"cloud_valley_pharmacy", "title":"于吉药舍", "name":"于吉", "at":Vector2(4310,1130),
		"door":Vector2(4560,1120), "return_at":Vector2(4440,1180), "out":"SW", "inside":Vector2(560,500), "in":"NE"},
	"nanhua": {"scene":"cloud_valley_study", "title":"南华书房", "name":"南华", "at":Vector2(4390,2160),
		"door":Vector2(4620,2190), "return_at":Vector2(4500,2250), "out":"SW", "inside":Vector2(560,500), "in":"NE"}
}
