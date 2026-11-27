// Painted three-value light: flat shade / mid / lit colours chosen in fragment(), banded here.
// ALBEDO is 1 and ambient is off (Godot multiplies DIFFUSE_LIGHT by ALBEDO), so the colour is only what light() returns.
void light() {
 float x = dot(NORMAL,LIGHT) * 0.5 + 0.5;
 x *= mix(1.0, smoothstep(0.30,0.70,ATTENUATION), shadow_amount);
 float s1 = smoothstep(band1 - band_soft, band1 + band_soft, x);
 float s2 = smoothstep(band2 - band_soft, band2 + band_soft, x);
 vec3 c = mix(mix(c_shade, c_mid, s1), c_lit, s2);
 vec3 lc = LIGHT_COLOR / PI;
 DIFFUSE_LIGHT += c * lc / max(max(lc.r, max(lc.g, lc.b)), 0.001) * ts_exposure;
}
