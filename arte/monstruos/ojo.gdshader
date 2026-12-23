// Ojos que brillan con su propio color y dejan negra la pupila.
shader_type spatial;

void fragment() {
	ALBEDO = COLOR.rgb * 0.5;
	EMISSION = COLOR.rgb * COLOR.rgb * 1.6;
	ROUGHNESS = 0.05;
	SPECULAR = 0.8;
}
