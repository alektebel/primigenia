// Shared soft three-band wrap light, art starting values for WL-T1.
void light() {
 float wrap = dot(NORMAL,LIGHT) * 0.5 + 0.5;
 float band = 0.30 + smoothstep(0.40,0.48,wrap)*0.30 + smoothstep(0.70,0.78,wrap)*0.40;
 vec3 tint = mix(vec3(0.25,0.65,0.72),vec3(1.10,1.08,0.62),band);
 float rim = pow(1.0-max(dot(NORMAL,VIEW),0.0),4.0)*max(dot(-LIGHT,VIEW),0.0)*0.22;
 DIFFUSE_LIGHT += ALBEDO * (tint * band + vec3(1.0,0.73,0.25)*rim) * LIGHT_COLOR * ATTENUATION / PI;
}
