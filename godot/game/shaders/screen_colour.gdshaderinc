// A colour picked on a Compatibility screen, written the same on both renderers. Compatibility puts what a shader writes to ALBEDO and EMISSION through its own
// sRGB-to-linear curve; Forward+ takes it as linear, so the same number came out much paler there. Pass such values through this once, last.
// Compatibility also hands over `source_color` textures and uniforms as stored (measured on 4.7.2: a texel of 128 reads 0.50, not 0.21), Forward+ decoded.
vec3 texture_linear(vec3 c) {   // for a shader that computes in linear light
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878);
#else
	return c;
#endif
}
vec3 texture_stored(vec3 c) {   // for one whose numbers were picked on the stored value
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return c;
#else
	return pow(c, vec3(1.0 / 2.2));
#endif
}
vec3 from_screen(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return c;
#else
	return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878);
#endif
}
