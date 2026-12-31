shader_type spatial;
render_mode unshaded, fog_disabled;

#define CUT
#include "res://shaders/world_cut.gdshaderinc"
#include "res://shaders/night_lights_body.gdshaderinc"
