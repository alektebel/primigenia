shader_type spatial;
render_mode specular_disabled;
#include "ts_bark.gdshaderinc"
void fragment() { ALBEDO = ts_bark(UV); ROUGHNESS = 0.95; }
