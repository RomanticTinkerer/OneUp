shader_type canvas_item;

uniform vec2 cam_pos = vec2(0.0);
uniform float cam_zoom = 1.0;
uniform vec2 screen_size = vec2(1280.0, 720.0);

// World units. SWELL + dot radius must stay under SPACING / 2, so a dot never leaves its cell.
const float SPACING = 48.0;
const float SWELL = 9.0;

// Two slow travelling sine waves in different directions, -1..1.
// Both periods divide 3600 s, so nothing jumps when TIME rolls over.
float wave(vec2 p, float t) {
	return 0.65 * sin(dot(p, vec2(0.0095, 0.0045)) - t * TAU / 6.0)
		+ 0.35 * sin(dot(p, vec2(-0.0050, 0.0125)) - t * TAU / 9.0);
}

void fragment() {
	// UV, not FRAGCOORD: stays in the same units as screen_size when the window is resized.
	vec2 screen = (UV - 0.5) * screen_size;
	float edge = length(UV - 0.5) * 1.414; // 0 in the middle, 1 in the corners

	vec3 col = mix(vec3(0.045, 0.047, 0.066), vec3(0.020, 0.020, 0.028), smoothstep(0.0, 1.0, edge));

	// Regular grid fixed in world space. Each dot only moves up and down around its own spot.
	vec2 world = screen / cam_zoom + cam_pos;
	vec2 home = floor(world / SPACING + 0.5) * SPACING;
	float h = wave(home, TIME);
	float crest = 0.5 + 0.5 * h;

	// Radius and softness in screen units. sqrt: dots grow slower than the zoom, so no blobs.
	float d = length(world - home + vec2(0.0, h * SWELL)) * cam_zoom;
	float r = 1.7 * sqrt(cam_zoom) * mix(0.82, 1.22, crest);
	float aa = fwidth(screen.x) * 0.9;
	float dot_mask = 1.0 - smoothstep(r - aa, r + aa, d);

	// Dimmer when zoomed out, where the grid gets dense.
	float alpha = mix(0.19, 0.50, crest * crest) * mix(0.6, 1.0, smoothstep(0.25, 1.0, cam_zoom));
	alpha *= 1.0 - 0.55 * smoothstep(0.35, 1.0, edge);
	col = mix(col, vec3(0.70, 0.77, 0.98), dot_mask * alpha);

	// tiny dither so the dark vignette doesn't band
	col += (fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) / 255.0;

	COLOR = vec4(col, 1.0);
}
