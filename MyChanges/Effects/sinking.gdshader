shader_type canvas_item;
// MyChanges/Effects: sinking into the deep water. Everything goes dark blue except a soft,
// rippling circle of light around you that gets smaller the deeper you sink.

// Where you are on the screen (0..1).
uniform vec2 center = vec2(0.5, 0.5);
// 0 = above the water, 1 = deep under it.
uniform float amount : hint_range(0.0, 1.0) = 0.0;
// Size of the light around you (part of the screen height).
uniform float radius : hint_range(0.0, 1.0) = 0.3;
// Screen width / height.
uniform float aspect = 1.7778;
uniform vec4 deep_color : source_color = vec4(0.008, 0.02, 0.04, 1.0);
uniform vec4 glow_color : source_color = vec4(0.16, 0.3, 0.42, 1.0);

void fragment() {
	vec2 d = (UV - center) * vec2(aspect, 1.0);
	float dist = length(d);
	// The edge of the light ripples like seen through moving water.
	float angle = atan(d.y, d.x);
	float wobble = sin(angle * 5.0 + TIME * 1.3) * 0.007 + sin(angle * 11.0 - TIME * 2.1) * 0.003;
	float outside = smoothstep(radius * 0.45, radius * 1.25, dist + wobble);

	// Faint wavering light bands (caustics), only in the light around you.
	float bands = sin(UV.x * 70.0 + TIME * 1.1 + sin(UV.y * 35.0 + TIME * 1.7) * 2.0);
	float caustic = pow(abs(bands), 22.0) * (1.0 - outside) * 0.18;

	// The water also gets darker towards the bottom of the screen.
	float down = smoothstep(0.2, 1.0, UV.y) * 0.25;

	vec3 color = mix(glow_color.rgb, deep_color.rgb, clamp(outside + down, 0.0, 1.0));
	color += vec3(0.35, 0.55, 0.7) * caustic;
	float alpha = amount * mix(0.38, 1.0, clamp(outside + down, 0.0, 1.0));
	COLOR = vec4(color, alpha);
}
