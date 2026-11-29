shader_type canvas_item;

uniform vec2 cam_pos = vec2(0.0);
uniform float cam_zoom = 1.0;
uniform vec2 screen_size = vec2(1280.0, 720.0);

vec2 hash2(vec2 c) {
	vec3 p = fract(vec3(c.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.xx + p.yz) * p.zy);
}

// One jittered dot per grid cell. parallax: how fast the layer follows the camera.
// radius and softness are in screen pixels at zoom 1.
float layer(vec2 screen, float parallax, float depth_zoom, float spacing, float radius, float softness) {
	float z = mix(1.0, cam_zoom, depth_zoom);
	vec2 g = (screen / z + cam_pos * parallax) / spacing;
	vec2 cell = floor(g);
	vec2 rnd = hash2(cell);
	vec2 center = vec2(0.5) + (rnd - 0.5) * 0.7;
	float d = length((g - cell - center) * spacing) * z;
	float r = radius * sqrt(z) * (0.75 + 0.5 * rnd.y);
	float aa = max(softness * r, 0.8);
	return (1.0 - smoothstep(r - aa, r + aa, d)) * (0.55 + 0.45 * rnd.x);
}

void fragment() {
	// UV, not FRAGCOORD: stays in the same units as screen_size when the window is resized.
	vec2 screen = (UV - 0.5) * screen_size;
	float edge = length(UV - 0.5) * 1.414; // 0 in the middle, 1 in the corners

	vec3 col = mix(vec3(0.045, 0.047, 0.066), vec3(0.020, 0.020, 0.028), smoothstep(0.0, 1.0, edge));

	float far = layer(screen, 0.15, 0.30, 46.0, 0.9, 0.6);
	float mid = layer(screen, 0.45, 0.65, 105.0, 1.6, 0.45);
	float near = layer(screen, 1.0, 1.0, 230.0, 2.6, 0.35);

	float fade = 1.0 - 0.55 * smoothstep(0.35, 1.0, edge);
	col = mix(col, vec3(0.55, 0.62, 0.85), far * 0.28 * fade);
	col = mix(col, vec3(0.72, 0.78, 0.95), mid * 0.36 * fade);
	col = mix(col, vec3(0.90, 0.93, 1.00), near * 0.45 * fade);

	// tiny dither so the dark vignette doesn't band
	col += (hash2(FRAGCOORD.xy).x - 0.5) / 255.0;

	COLOR = vec4(col, 1.0);
}
