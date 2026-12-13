shader_type spatial;
render_mode diffuse_burley, specular_disabled;

#include "ground_paint.gdshaderinc"

void fragment() {
	ALBEDO = terrain_color(paint_uv());
	ROUGHNESS = 1.0;
}
