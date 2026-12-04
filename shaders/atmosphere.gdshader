shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.25;
uniform float grain_strength : hint_range(0.0, 0.2) = 0.025;
uniform float chroma_strength : hint_range(0.0, 0.01) = 0.0012;
uniform float scanline_strength : hint_range(0.0, 0.3) = 0.05;
uniform bool enable_grain = true;
uniform bool enable_chroma = true;
uniform bool enable_scanlines = false;

float rand(vec2 co) {
	return fract(sin(dot(co.xy, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 col;

	if (enable_chroma) {
		vec2 offset = vec2(chroma_strength, 0.0);
		float r = texture(screen_tex, uv + offset).r;
		float g = texture(screen_tex, uv).g;
		float b = texture(screen_tex, uv - offset).b;
		col = vec3(r, g, b);
	} else {
		col = texture(screen_tex, uv).rgb;
	}

	if (enable_scanlines) {
		float s = sin(uv.y * 540.0 * 3.14159);
		col *= 1.0 - scanline_strength * (0.5 + 0.5 * s);
	}

	if (enable_grain) {
		float n = rand(uv + vec2(fract(TIME * 0.37), fract(TIME * 0.71))) - 0.5;
		col += n * grain_strength;
	}

	// Subtle edge vignette
	vec2 d = uv - vec2(0.5);
	float vig = 1.0 - dot(d, d) * vignette_strength * 1.4;
	col *= clamp(vig, 0.65, 1.0);

	COLOR = vec4(col, 1.0);
}
