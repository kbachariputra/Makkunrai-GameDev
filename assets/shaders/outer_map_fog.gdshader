shader_type canvas_item;

uniform vec2 map_min = vec2(0.0, 0.0);
uniform vec2 map_max = vec2(1152.0, 648.0);
uniform float inner_feather : hint_range(16.0, 400.0) = 110.0;
uniform float outer_solid_dist : hint_range(32.0, 600.0) = 160.0;

uniform vec4 fog_color_inner : source_color = vec4(0.11, 0.14, 0.16, 0.85);
uniform vec4 fog_color_outer : source_color = vec4(0.04, 0.06, 0.08, 1.0);

uniform sampler2D noise_tex : hint_default_white, filter_linear, repeat_enable;
uniform float pixel_size : hint_range(1.0, 16.0) = 4.0;
uniform float noise_scale : hint_range(0.0005, 0.03) = 0.002;
uniform float scroll_speed = 12.0;
uniform vec2 wind_dir_a = vec2(1.0, 0.25);
uniform vec2 wind_dir_b = vec2(-0.6, 0.35);

varying vec2 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 snapped = floor(v_world_pos / pixel_size) * pixel_size;

	// sdf < 0 di dalam map, 0 tepat di garis batas, > 0 di luar map
	vec2 center = (map_min + map_max) * 0.5;
	vec2 half_size = max((map_max - map_min) * 0.5, vec2(1.0));
	vec2 q = abs(snapped - center) - half_size;
	float sdf = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0);

	vec2 dir_a = length(wind_dir_a) > 0.001 ? normalize(wind_dir_a) : vec2(1.0, 0.0);
	vec2 dir_b = length(wind_dir_b) > 0.001 ? normalize(wind_dir_b) : vec2(-1.0, 0.0);

	vec2 uv_a = snapped * noise_scale + dir_a * (TIME * scroll_speed * noise_scale);
	vec2 uv_b = snapped * (noise_scale * 1.65) + dir_b * (TIME * scroll_speed * 0.7 * noise_scale);

	float n1 = texture(noise_tex, uv_a).r;
	float n2 = texture(noise_tex, uv_b).r;
	float mist = clamp(n1 * 0.65 + n2 * 0.35, 0.0, 1.0);

	float edge_noise = (mist - 0.5) * inner_feather * 0.9;
	float edge_alpha = smoothstep(-inner_feather, outer_solid_dist, sdf + edge_noise);
	float outer_solid = smoothstep(0.0, outer_solid_dist, sdf);
	float final_alpha = clamp(max(edge_alpha, outer_solid), 0.0, 1.0);

	vec3 col = mix(fog_color_inner.rgb, fog_color_outer.rgb, smoothstep(0.0, 1.0, final_alpha * (0.7 + 0.3 * mist)));
	COLOR = vec4(col, final_alpha * mix(fog_color_inner.a, fog_color_outer.a, outer_solid));
}