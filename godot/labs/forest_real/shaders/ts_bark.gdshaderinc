// Painted vertical crevices and a broad warm lit stripe. C uses scanned bark.
vec3 ts_bark(vec2 uv) {
 float stripe = sin(uv.x * 75.0 + sin(uv.y * 1.7) * 1.2);
 float crack = smoothstep(0.82, 0.98, stripe);
 float band = smoothstep(-0.5, 0.7, sin(uv.x * 6.283));
 return mix(vec3(0.24, 0.09, 0.055), vec3(0.48, 0.25, 0.13), band) * (1.0 - crack * 0.35);
}
