shader_type canvas_item;
// MyChanges/Effects: makes the whole game darker and colder, keeps the lights glowing, and
// closes in with a slowly breathing vignette (darker and tighter as sanity drops).

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;

// How bright the dark parts stay (1 = unchanged).
uniform float brightness : hint_range(0.0, 1.0) = 0.68;
// Bright things (the orb, eyes, fireflies, the moon) keep their light from here up.
uniform float light_from : hint_range(0.0, 1.0) = 0.6;
uniform float light_to : hint_range(0.0, 1.0) = 0.95;
// Washes out colour a little, toward a cold blue grey.
uniform float desaturate : hint_range(0.0, 1.0) = 0.35;
uniform vec3 cold_tint = vec3(0.82, 0.88, 1.06);
// Contrast in the shadows (more = deeper blacks).
uniform float shadow_crush : hint_range(1.0, 2.0) = 1.06;
// Brings out the details (bark, leaves, grass): a gentle local contrast boost.
uniform float detail : hint_range(0.0, 3.0) = 1.1;
uniform float detail_radius : hint_range(0.5, 6.0) = 2.0;
uniform float detail_limit : hint_range(0.0, 0.5) = 0.035;

uniform vec4 vignette_color : source_color = vec4(0.0, 0.0, 0.012, 1.0);
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.75;
// Where the vignette starts and where it is full (distance from the middle, 0.5 = edge).
uniform float vignette_inner : hint_range(0.0, 1.0) = 0.28;
uniform float vignette_outer : hint_range(0.0, 1.5) = 0.86;
uniform float breathe : hint_range(0.0, 0.1) = 0.025;
// 0 = calm, 1 = losing your mind: the vignette closes in.
uniform float dread : hint_range(0.0, 1.0) = 0.0;
uniform float grain : hint_range(0.0, 0.2) = 0.035;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec3 color = texture(screen_texture, SCREEN_UV).rgb;
	// Details stand out more: compare with the soft surroundings and push the difference.
	vec2 step_uv = SCREEN_PIXEL_SIZE * detail_radius;
	vec3 around = (texture(screen_texture, SCREEN_UV + vec2(step_uv.x, 0.0)).rgb
		+ texture(screen_texture, SCREEN_UV - vec2(step_uv.x, 0.0)).rgb
		+ texture(screen_texture, SCREEN_UV + vec2(0.0, step_uv.y)).rgb
		+ texture(screen_texture, SCREEN_UV - vec2(0.0, step_uv.y)).rgb) * 0.25;
	// Only small differences (texture) are boosted; strong edges are left alone, so outlines
	// do not get a bright halo.
	vec3 difference = clamp(color - around, vec3(-detail_limit), vec3(detail_limit));
	color = max(color + difference * detail, vec3(0.0));
	float lum = dot(color, vec3(0.299, 0.587, 0.114));

	// Bright lights keep their colour and shine.
	float light = smoothstep(light_from, light_to, lum);

	// Cold and a little washed out (not the lights: the orb stays warm).
	vec3 grey = vec3(lum) * cold_tint;
	color = mix(color, grey, desaturate * (1.0 - light));

	// Darker, with deeper shadows.
	color = pow(max(color, vec3(0.0)), vec3(shadow_crush)) * mix(brightness, 1.0, light)
		+ color * light * 0.15;

	// The vignette: an oval of darkness that slowly breathes and creeps in.
	vec2 centered = SCREEN_UV - vec2(0.5, 0.47);
	centered.x *= (SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x) * 0.78;
	float distance_from_middle = length(centered);
	float breath = breathe * sin(TIME * 0.9) + breathe * 0.5 * sin(TIME * 2.3 + 1.7);
	float inner = vignette_inner - 0.14 * dread + breath;
	float outer = vignette_outer - 0.22 * dread + breath;
	float shade = smoothstep(inner, outer, distance_from_middle);
	shade = shade * shade * (3.0 - 2.0 * shade);
	color = mix(color, vignette_color.rgb, shade * clamp(vignette_strength + 0.1 * dread, 0.0, 1.0));

	// Fine film grain, stronger in the dark.
	float noise = hash(floor(FRAGCOORD.xy) + fract(TIME * 7.0) * 97.0) - 0.5;
	color += noise * grain * (1.0 - lum * 0.7);

	COLOR = vec4(color, 1.0);
}
