shader_type canvas_item;

uniform float darken_amount : hint_range(0.0, 0.8) = 0.25;
uniform float desaturate_amount : hint_range(0.0, 1.0) = 1.0;
uniform vec3 shadow_tint : source_color = vec3(0.10, 0.11, 0.13);
uniform float shadow_tint_strength : hint_range(0.0, 1.0) = 0.72;

void fragment() {
    vec4 sprite = COLOR;
    float luminance = dot(sprite.rgb, vec3(0.299, 0.587, 0.114));
    sprite.rgb = mix(sprite.rgb, vec3(luminance), desaturate_amount);
    sprite.rgb = mix(sprite.rgb, shadow_tint, shadow_tint_strength);
    sprite.rgb *= 1.0 - darken_amount;
    COLOR = sprite;
}