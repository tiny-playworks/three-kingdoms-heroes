shader_type canvas_item;
render_mode unshaded;

uniform sampler2D earth : source_color, repeat_enable, filter_linear;
uniform sampler2D verge : source_color, repeat_enable, filter_linear;
uniform sampler2D stone : source_color, repeat_enable, filter_linear;
uniform float surface_density = 1.0;
varying vec2 ground;

void vertex() {
	ground = VERTEX;
}

float grain(vec2 coord) {
	vec3 n = fract(coord.xyx * vec3(.1031, .1030, .0973));
	n += dot(n, n.yzx + 33.33);
	return fract((n.x + n.y) * n.z);
}

float box_sdf(vec2 p, vec2 center, vec2 half_span) {
	vec2 q = abs(p - center) - half_span;
	return max(q.x, q.y);
}

void fragment() {
	// Xuchang 2:1 isometric street axes centered on XuchangPaving.ORIGIN (4600, 560).
	// u = SE axis (xy.y + xy.x * 0.5), v = SW axis (xy.y - xy.x * 0.5).
	vec2 xy = ground - vec2(4600.0, 560.0);
	vec2 p = vec2(xy.y + xy.x * 0.5, xy.y - xy.x * 0.5);

	// 1. Main Zhuque Avenue (straight, wide imperial boulevard u = 980, v = 140..2040)
	float avenue = box_sdf(p, vec2(980.0, 1080.0), vec2(155.0, 980.0));
	// 2. North Prefectural Yamen Outer Plaza (u = 450..1180, v = 110..620)
	float plaza = box_sdf(p, vec2(815.0, 365.0), vec2(370.0, 265.0));
	// 3. West Granary Alley (v = 640, u = 20..980)
	float west_alley = box_sdf(p, vec2(490.0, 650.0), vec2(490.0, 72.0));
	// 4. East Bookshop Arcade & Cross Street (v = 650, u = 980..1760; bookshop front u = 1660, v = 250..720)
	float east_cross = box_sdf(p, vec2(1370.0, 650.0), vec2(410.0, 76.0));
	float bookshop_court = box_sdf(p, vec2(1660.0, 480.0), vec2(135.0, 250.0));
	// 5. Tea Pavilion Forecourt (u = 640..980, v = 1040..1440)
	float tea_court = box_sdf(p, vec2(780.0, 1240.0), vec2(160.0, 220.0));
	// 6. Armory & Forge Apron + East Charcoal Lane (v = 1270, u = 980..1950)
	float armory_apron = box_sdf(p, vec2(1465.0, 1280.0), vec2(490.0, 130.0));
	float charcoal_yard = box_sdf(p, vec2(1855.0, 1285.0), vec2(175.0, 165.0));
	// 7. South Gate Inspection Plaza (u = 740..1220, v = 1720..2020)
	float south_gate = box_sdf(p, vec2(980.0, 1860.0), vec2(230.0, 170.0));

	float formal_stone = min(avenue, min(plaza, min(west_alley, min(east_cross, min(bookshop_court, min(tea_court, south_gate))))));
	float work_yard = min(armory_apron, charcoal_yard);
	float district_edge = box_sdf(p, vec2(1050.0, 960.0), vec2(1200.0, 1120.0));

	vec2 uv = xy * vec2(1.0, 1.35) * surface_density;
	vec2 ps = p * surface_density;
	vec3 soil = texture(earth, uv / 420.0).rgb;
	vec3 grass = texture(verge, uv / 460.0).rgb;
	vec3 grit = texture(stone, uv / 340.0).rgb;

	// Outer tamped loess & sparse verge outside formal walls (drier, more ordered than Huaiyin).
	float wear = (soil.g - 0.52) * 20.0 + (grit.r - 0.54) * 10.0;
	float verge_mix = smoothstep(-25.0, 65.0, min(district_edge, min(formal_stone, work_yard) - 42.0) + wear * 1.4);
	vec3 outer_base = mix(soil * vec3(0.86, 0.83, 0.78), grass * vec3(0.79, 0.78, 0.67), verge_mix * 0.55);

	// Formal imperial blue-grey Han flagstones (crisper, cooler, more regular than village gravel).
	float row = floor(ps.y / 30.0);
	vec2 cell = vec2(ps.x + mod(row, 2.0) * 32.0, ps.y) / vec2(64.0, 30.0);
	float tile_id = grain(floor(cell));
	vec2 joint = (0.5 - abs(fract(cell) - 0.5)) * vec2(64.0, 30.0);
	float gap = min(joint.x, joint.y) + (grit.g - 0.48) * 1.0;
	float bevel = smoothstep(0.25, 1.55, gap);
	float tile_shade = (tile_id - 0.5) * 0.045 + (grit.r - 0.5) * 0.14 + (soil.g - 0.54) * 0.08;
	vec3 flagstone = vec3(0.60, 0.59, 0.56) + tile_shade;
	flagstone += 0.045 * (1.0 - smoothstep(1.0, 2.4, gap)) * bevel;
	flagstone *= mix(0.70, 1.0, bevel);

	// Central axial curb runners along Zhuque Avenue for crisp imperial order.
	float curb_line = min(abs(abs(p.x - 980.0) - 142.0), abs(abs(p.x - 980.0) - 16.0));
	float curb_mark = (1.0 - smoothstep(2.0, 8.0, curb_line)) * (1.0 - smoothstep(-10.0, 12.0, avenue));
	flagstone = mix(flagstone, flagstone * vec3(1.08, 1.06, 1.01), curb_mark * 0.55);

	// Armory / Charcoal yard tamped ash-stone surface (distinct industrial grit near the forge).
	vec3 forge_floor = mix(soil * vec3(0.72, 0.68, 0.63), grit * vec3(0.58, 0.56, 0.54), 0.62);
	float soot = 1.0 - smoothstep(0.0, 180.0, length(p - vec2(1810.0, 1245.0)));
	forge_floor = mix(forge_floor, forge_floor * vec3(0.74, 0.72, 0.70), soot * 0.65);

	float work_mask = 1.0 - smoothstep(-18.0, 18.0, work_yard + wear * 0.5);
	float stone_mask = 1.0 - smoothstep(-14.0, 14.0, formal_stone + wear * 0.35);

	vec3 col = mix(outer_base, forge_floor, work_mask * 0.90);
	col = mix(col, flagstone, stone_mask * 0.95);
	COLOR = vec4(col, 1.0);
}
