shader_type canvas_item;

// Pixel-exact behind-occluder silhouette & grounding ring shader.
// Draws strictly where an actual solid foreground sprite covers the actor,
// never bleeding onto unoccluded limbs or open street tiles.

uniform sampler2D occ_tex_0;
uniform vec2 occ_pos_0 = vec2(0.0);
uniform vec2 occ_offset_0 = vec2(0.0);
uniform vec2 occ_scale_0 = vec2(1.0);
uniform vec2 occ_size_0 = vec2(1.0);
uniform float occ_active_0 = 0.0;

uniform sampler2D occ_tex_1;
uniform vec2 occ_pos_1 = vec2(0.0);
uniform vec2 occ_offset_1 = vec2(0.0);
uniform vec2 occ_scale_1 = vec2(1.0);
uniform vec2 occ_size_1 = vec2(1.0);
uniform float occ_active_1 = 0.0;

uniform float silhouette_alpha = 0.0;
uniform float is_ring = 0.0;
uniform vec4 fill_color : source_color = vec4(0.12, 0.22, 0.27, 0.48);
uniform vec4 rim_color : source_color = vec4(0.95, 0.87, 0.66, 0.90);

varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float sample_occ(sampler2D tex, vec2 pos, vec2 off, vec2 scl, vec2 sz, float active) {
	if (active < 0.5 || abs(scl.x) < 0.0001 || abs(scl.y) < 0.0001 || sz.x < 1.0 || sz.y < 1.0) {
		return 0.0;
	}
	vec2 local_px = (world_pos - pos) / scl - off;
	vec2 uv = local_px / sz;
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		return 0.0;
	}
	return texture(tex, uv).a;
}

void fragment() {
	if (silhouette_alpha <= 0.001) {
		COLOR = vec4(0.0);
	} else {
		float occ_a = max(
			sample_occ(occ_tex_0, occ_pos_0, occ_offset_0, occ_scale_0, occ_size_0, occ_active_0),
			sample_occ(occ_tex_1, occ_pos_1, occ_offset_1, occ_scale_1, occ_size_1, occ_active_1)
		);
		float mask = smoothstep(0.28, 0.55, occ_a);
		if (mask <= 0.001) {
			COLOR = vec4(0.0);
		} else if (is_ring > 0.5) {
			vec4 ring_col = texture(TEXTURE, UV);
			COLOR = vec4(ring_col.rgb, ring_col.a * mask * silhouette_alpha);
		} else {
			float a = texture(TEXTURE, UV).a;
			vec2 px = TEXTURE_PIXEL_SIZE * 2.0;
			float n1 = texture(TEXTURE, UV + vec2(px.x, 0.0)).a;
			float n2 = texture(TEXTURE, UV - vec2(px.x, 0.0)).a;
			float n3 = texture(TEXTURE, UV + vec2(0.0, px.y)).a;
			float n4 = texture(TEXTURE, UV - vec2(0.0, px.y)).a;
			float min_n = min(min(n1, n2), min(n3, n4));
			float edge = clamp((a - min_n) * 2.4, 0.0, 1.0);
			float body = smoothstep(0.18, 0.55, a);
			vec3 rgb = mix(fill_color.rgb, rim_color.rgb, edge);
			float out_a = mix(fill_color.a, rim_color.a, edge) * body * mask * silhouette_alpha;
			COLOR = vec4(rgb, out_a);
		}
	}
}
