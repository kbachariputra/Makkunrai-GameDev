shader_type canvas_item;

// Isi dengan res://assets/shaders/shared_noise.tres
uniform sampler2D noise_tex : hint_default_white, filter_linear, repeat_enable;

uniform float pixel_size : hint_range(1.0, 16.0) = 4.0;
uniform float noise_scale : hint_range(0.0005, 0.03) = 0.006;
uniform float flow_speed : hint_range(0.0, 3.0) = 0.35;
uniform vec2 flow_dir_a = vec2(1.0, 0.2);
uniform vec2 flow_dir_b = vec2(-0.45, 0.85);

// 0.0 = air tenang, 1.0 = gelisah (saat ritual Tali Janji / skill check)
uniform float ritual_intensity : hint_range(0.0, 1.0) = 0.0;

uniform vec4 ripple_color : source_color = vec4(0.55, 0.82, 0.86, 1.0);
uniform vec4 shimmer_color : source_color = vec4(0.95, 0.89, 0.71, 1.0); // Selaras #f2e3b6
uniform vec4 ritual_tint_color : source_color = vec4(0.45, 0.78, 0.72, 1.0);
uniform float ripple_strength : hint_range(0.0, 1.0) = 0.28;
uniform float shimmer_threshold : hint_range(0.45, 0.90) = 0.68;
uniform float shimmer_strength : hint_range(0.0, 1.0) = 0.45;
uniform float deep_wave_darkness : hint_range(0.0, 0.5) = 0.16;

// Biarkan 0.0 jika dipasang di TileMapLayer agar piksel tile sebelah di atlas tidak bocor!
// Naikkan (mis. 0.002 - 0.008) hanya untuk Sprite2D/TextureRect air yang berdiri sendiri.
uniform float uv_distortion_strength : hint_range(0.0, 0.03) = 0.0;

// Centang true hanya jika dipasang pada ColorRect / Polygon2D transparan di atas air TileMapLayer gabungan
uniform bool overlay_only = false;

varying vec2 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 snapped = floor(v_world_pos / pixel_size) * pixel_size;
	float speed_mult = mix(1.0, 2.8, ritual_intensity);
	float t = TIME * flow_speed * speed_mult;

	vec2 dir_a = length(flow_dir_a) > 0.001 ? normalize(flow_dir_a) : vec2(1.0, 0.0);
	vec2 dir_b = length(flow_dir_b) > 0.001 ? normalize(flow_dir_b) : vec2(0.0, 1.0);

	vec2 uv_a = snapped * noise_scale + dir_a * (t * 0.18);
	vec2 uv_b = snapped * (noise_scale * 1.6) + dir_b * (t * 0.13);
	float n1 = texture(noise_tex, uv_a).r;
	float n2 = texture(noise_tex, uv_b).r;
	float combined = n1 * 0.55 + n2 * 0.45;

	// Pita riak terkuantisasi (pixel-stepped)
	float wave_band = smoothstep(0.54, 0.58, combined) * (1.0 - smoothstep(0.62, 0.67, combined));
	float pulse_ring = 0.5 + 0.5 * sin((snapped.y * 0.06) + n1 * 5.0 - t * 4.5);
	float ritual_band = smoothstep(0.84, 0.90, pulse_ring) * ritual_intensity * 0.55;
	float ripple_mask = clamp(wave_band + ritual_band, 0.0, 1.0);

	// Kilau titik-titik permukaan
	float shimmer_n = texture(noise_tex, snapped * (noise_scale * 2.2) - dir_a * (t * 0.25)).r;
	float shimmer_thresh = mix(shimmer_threshold, shimmer_threshold - 0.14, ritual_intensity);
	float shimmer_mask = step(shimmer_thresh, shimmer_n * 0.65 + n1 * 0.35);

	// Lembah gelombang gelap agar air tidak terasa datar
	float trough_mask = step(combined, 0.42);

	if (overlay_only) {
		float alpha = 0.0;
		vec3 col = mix(ripple_color.rgb, ritual_tint_color.rgb, ritual_intensity * 0.5);

		if (trough_mask > 0.5) {
			col = vec3(0.03, 0.06, 0.08);
			alpha = deep_wave_darkness;
		}
		if (ripple_mask > 0.0) {
			col = mix(col, ripple_color.rgb, 0.85);
			alpha = max(alpha, ripple_mask * ripple_strength);
		}
		if (shimmer_mask > 0.5) {
			col = shimmer_color.rgb;
			alpha = max(alpha, shimmer_strength);
		}
		COLOR = vec4(col, alpha * COLOR.a);
	} else {
		vec2 sample_uv = UV;
		if (uv_distortion_strength > 0.0) {
			float distort_scale = mix(1.0, 2.1, ritual_intensity);
			vec2 offset = vec2(n1 - 0.5, n2 - 0.5) * 2.0 * uv_distortion_strength * distort_scale;
			vec2 tex_step = max(TEXTURE_PIXEL_SIZE, vec2(0.00001));
			offset = floor(offset / tex_step + 0.5) * tex_step;
			sample_uv = clamp(UV + offset, vec2(0.0), vec2(1.0));
		}

		vec4 base_col = texture(TEXTURE, sample_uv) * COLOR;
		vec3 out_rgb = base_col.rgb;

		out_rgb = mix(out_rgb, out_rgb * (1.0 - deep_wave_darkness), trough_mask);
		out_rgb = mix(out_rgb, ripple_color.rgb, ripple_mask * ripple_strength);
		out_rgb = mix(out_rgb, out_rgb * mix(vec3(1.0), ritual_tint_color.rgb * 1.15, 0.6), ritual_intensity * 0.35);
		out_rgb = mix(out_rgb, shimmer_color.rgb, shimmer_mask * shimmer_strength);

		COLOR = vec4(out_rgb, base_col.a);
	}
}