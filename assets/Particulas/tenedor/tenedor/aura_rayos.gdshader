shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec4 color_centro : source_color = vec4(1.0, 0.95, 0.6, 1.0);
uniform vec4 color_borde : source_color = vec4(1.0, 0.7, 0.05, 1.0);

uniform int rayos = 12;                                  
uniform float velocidad = 0.12;                         
uniform float grosor : hint_range(0.05, 0.95) = 0.45;    
uniform float suavidad : hint_range(0.0, 0.5) = 0.08;    
uniform float caida : hint_range(0.2, 3.0) = 1.0;        
uniform float halo : hint_range(0.0, 2.0) = 0.8;       
uniform float intensidad : hint_range(0.0, 4.0) = 1.5;   
uniform float retroceso = 0.6;                   
uniform float hueco : hint_range(0.0, 0.8) = 0.25;       

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
	VERTEX.z -= retroceso;
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = length(p);
	float ang = atan(p.y, p.x) + TIME * velocidad * 6.2831853;

	float onda = abs(sin(ang * float(rayos) * 0.5));
	float umbral = 1.0 - grosor;
	float mascara = smoothstep(umbral, umbral + suavidad, onda);
	mascara *= smoothstep(hueco, hueco + 0.15, r);


	float largo = pow(clamp(1.0 - r, 0.0, 1.0), caida);
	float orilla = 1.0 - smoothstep(0.75, 1.0, r);

	float nucleo = halo * (1.0 - smoothstep(0.0, 0.5, r));

	float a = clamp(mascara * largo + nucleo, 0.0, 1.0) * orilla;
	ALBEDO = mix(color_centro.rgb, color_borde.rgb, clamp(r, 0.0, 1.0)) * intensidad;
	ALPHA = a;
}
