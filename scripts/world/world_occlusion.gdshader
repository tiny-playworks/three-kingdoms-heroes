shader_type canvas_item;

// Unified pure-2D multi-actor world-space occlusion cutaway shader.
// Preserves solid foreground structure (building front walls/foundations, tree trunks/roots,
// shed posts) while cleanly parting only the overhanging region covering actors behind it.
// Supports up to 8 simultaneous actors plus legacy single-traveller fallback (overworld_map.gd).

uniform int actor_count = 0;
uniform vec4 actor_pos[8];    // xy = world foot pos, z = smooth reveal weight (0..1), w = radius_scale
uniform vec4 actor_shape[8];  // x = body height px, y = cutout strength (0..1), z = foot ground pad px, w = reserved

// Legacy single-traveller uniform preserved for overworld_map.gd when actor_count == 0.
uniform vec2 traveller = vec2(-99999.0, -99999.0);

// 0 = building roof/eave, 1 = tree canopy, 2 = tall prop / shed / curtain / doorway lintel
uniform int occluder_kind = 0;
// Lower fraction of sprite UV.y protected as grounded base (building foundation / tree trunk & roots).
uniform float base_protect_uv = 0.78;
// Warm dark overhang rim shading along cutaway boundary (separates foreground overhang from ground behind).
uniform float rim_shadow = 0.36;
uniform float feather_inner = 0.76;
uniform float feather_outer = 1.18;
// Optional explicit world-space Y-sort pivot override (for child sprites or custom depth pivots).
uniform float pivot_y_override = -99999.0;
// Optional indoor room lighting match (0 = none, 1 = huaiyin warm room, 2 = xuchang imperial forge)
uniform int room_light_mode = 0;

varying vec2 world_pos;
varying float obj_pivot_y;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	obj_pivot_y = pivot_y_override > -90000.0 ? pivot_y_override : MODEL_MATRIX[3].y;
}

float smin(float a, float b, float k) {
	float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
	return mix(b, a, h) - k * h * (1.0 - h);
}

void fragment() {
	vec4 col = COLOR;

	if (room_light_mode == 1) {
		vec2 p = UV * vec2(1280.0, 720.0);
		float edge = smoothstep(0.50, 1.0, length((p - vec2(638.0, 414.0)) / vec2(296.0, 279.0)));
		float sun = 1.0 - smoothstep(0.0, 1.0, length((p - vec2(518.0, 549.0)) / vec2(138.0, 126.0)));
		float lamp = 1.0 - smoothstep(0.0, 1.0, length((p - vec2(719.0, 382.0)) / vec2(141.0, 111.0)));
		col.rgb *= vec3(1.02, 0.99, 0.94) - edge * vec3(0.34, 0.35, 0.31) + (sun + lamp) * vec3(0.21, 0.14, 0.05);
	} else if (room_light_mode == 2) {
		vec2 p = UV * vec2(1280.0, 720.0);
		float edge = smoothstep(0.48, 1.0, length((p - vec2(638.0, 414.0)) / vec2(298.0, 280.0)));
		float door_light = 1.0 - smoothstep(0.0, 1.0, length((p - vec2(518.0, 549.0)) / vec2(138.0, 126.0)));
		float hearth = 1.0 - smoothstep(0.0, 1.0, length((p - vec2(548.0, 382.0)) / vec2(148.0, 118.0)));
		vec3 tint = vec3(0.93, 0.96, 1.01) - edge * vec3(0.32, 0.30, 0.27);
		tint += door_light * vec3(0.14, 0.15, 0.16) + hearth * vec3(0.24, 0.11, 0.03);
		col.rgb *= tint;
	}

	if (actor_count <= 0) {
		if (traveller.x > -90000.0) {
			float in_front = step(traveller.y, obj_pivot_y);
			vec2 delta = world_pos - traveller;
			float radius = length((delta + vec2(0.0, 51.0)) / vec2(42.0, 76.0));
			col.a *= 1.0 - in_front * 0.88 * (1.0 - smoothstep(0.64, 1.55, radius));
		}
		COLOR = col;
	} else {
		float max_cut = 0.0;
		float max_rim = 0.0;

		for (int i = 0; i < 8; i++) {
			if (i >= actor_count) {
				break;
			}
			vec4 ap = actor_pos[i];
			float weight = ap.z;
			if (weight <= 0.001) {
				continue;
			}
			vec2 foot = ap.xy;
			float depth_gap = obj_pivot_y - foot.y;
			if (depth_gap <= 0.5) {
				continue;
			}
			float depth_fade = smoothstep(0.5, 10.0, depth_gap);

			vec4 ash = actor_shape[i];
			float h = max(ash.x, 40.0);
			float strength = ash.y;
			float foot_pad = ash.z;
			float rscale = max(ap.w, 0.5);

			// 1. Vertical body capsule (head through boots, hugs human form)
			float rx_body = h * 0.34 * rscale;
			float seg_top = foot.y - h * 0.88;
			float seg_bot = foot.y - h * 0.14;
			vec2 cap_pt = vec2(foot.x, clamp(world_pos.y, seg_top, seg_bot));
			float d_body = length((world_pos - cap_pt) / vec2(rx_body, rx_body * 1.06));

			// 2. 2:1 isometric ground-contact oval around soles & shadow
			float rx_foot = h * 0.48 * rscale;
			float ry_foot = rx_foot * 0.48;
			float d_foot = length((world_pos - vec2(foot.x, foot.y + 3.0)) / vec2(rx_foot, ry_foot));

			float d = smin(d_body, d_foot, 0.22);

			// Organic leafy edge modulation for tree canopies
			if (occluder_kind == 1) {
				float leaf_wobble = 0.065 * sin(world_pos.x * 0.14 + world_pos.y * 0.08) * cos(world_pos.y * 0.16 - world_pos.x * 0.06);
				d += leaf_wobble;
			}

			// Protect grounded structure below actor foot plane & tree trunks/roots
			float protect = 1.0;
			if (occluder_kind == 0) {
				float below_foot = 1.0 - smoothstep(foot.y + foot_pad, foot.y + foot_pad + 18.0, world_pos.y);
				protect *= below_foot;
				float plinth_guard = 1.0 - smoothstep(base_protect_uv, min(1.0, base_protect_uv + 0.10), UV.y) * smoothstep(38.0, 95.0, depth_gap);
				protect *= mix(0.25, 1.0, plinth_guard);
			} else if (occluder_kind == 1) {
				float in_trunk_x = 1.0 - smoothstep(0.14, 0.26, abs(UV.x - 0.50));
				float in_trunk_y = smoothstep(base_protect_uv - 0.06, base_protect_uv + 0.06, UV.y);
				float trunk_mask = in_trunk_x * in_trunk_y * smoothstep(28.0, 72.0, depth_gap);
				protect *= (1.0 - trunk_mask);
			} else if (occluder_kind == 2) {
				float below_foot = 1.0 - smoothstep(foot.y + foot_pad, foot.y + foot_pad + 16.0, world_pos.y);
				protect *= below_foot;
			}

			float hole = (1.0 - smoothstep(feather_inner, feather_outer, d)) * weight * depth_fade * protect;
			max_cut = max(max_cut, hole * strength);

			float rim_band = smoothstep(feather_inner - 0.06, feather_outer, d) * (1.0 - smoothstep(feather_outer, feather_outer + 0.34, d));
			max_rim = max(max_rim, rim_band * weight * depth_fade * protect);
		}

		col.rgb *= mix(1.0, 1.0 - rim_shadow, max_rim);
		col.a *= clamp(1.0 - max_cut, 0.0, 1.0);
		COLOR = col;
	}
}
