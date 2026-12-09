class_name TerrainLook
extends RefCounted
## Texturas provisorias do terreno, geradas por ruido em tempo de execucao.
## Baseado no exemplo CodeGenerated.gd do Terrain3D (MIT). Troca por texturas
## de verdade (Poly Haven, CC0) na Fase 2.

const SIZE := 256


static func apply(terrain: Terrain3D) -> void:
	# Tons quase neutros: a cor de cada bioma vem do mapa de cores gravado pelo baker.
	var grass := await _texture_asset("Grama", Color.from_hsv(0.22, 0.14, 0.62), Color.from_hsv(0.20, 0.12, 0.85), 0.05, 1.0)
	var rock := await _texture_asset("Rocha", Color.from_hsv(0.08, 0.06, 0.50), Color.from_hsv(0.08, 0.05, 0.72), 0.07, 0.3)
	terrain.material.world_background = Terrain3DMaterial.NONE
	terrain.material.auto_shader_enabled = true
	terrain.material.set_shader_param("auto_slope", 1.5)
	terrain.material.set_shader_param("auto_height_reduction", 0.0)
	terrain.material.set_shader_param("blend_sharpness", 0.9)
	terrain.assets.set_texture_asset(0, grass)
	terrain.assets.set_texture_asset(1, rock)
	terrain.assets.update_texture_list()
	# No autoshader do Terrain3D 1.1 o "overlay" cobre o plano e a "base" aparece na
	# inclinacao (auto_blend = 1 no chao plano). Por isso: base = rocha, overlay = grama.
	terrain.material.set_shader_param("auto_base_texture", 1)
	terrain.material.set_shader_param("auto_overlay_texture", 0)


static func _texture_asset(asset_name: String, dark: Color, light: Color, uv_scale: float,
		height_strength: float) -> Terrain3DTextureAsset:
	var gradient := Gradient.new()
	gradient.set_color(0, dark)
	gradient.set_color(1, light)
	var fnl := FastNoiseLite.new()
	fnl.frequency = 0.03

	var alb := NoiseTexture2D.new()
	alb.width = SIZE
	alb.height = SIZE
	alb.seamless = true
	alb.noise = fnl
	alb.color_ramp = gradient
	await alb.changed
	var alb_img := alb.get_image()
	alb_img.convert(Image.FORMAT_RGBA8)
	for x in SIZE:
		for y in SIZE:
			var c := alb_img.get_pixel(x, y)
			c.a = c.v * height_strength
			alb_img.set_pixel(x, y, c)
	alb_img.generate_mipmaps()

	var nrm := NoiseTexture2D.new()
	nrm.width = SIZE
	nrm.height = SIZE
	nrm.as_normal_map = true
	nrm.seamless = true
	nrm.noise = fnl
	await nrm.changed
	var nrm_img := nrm.get_image()
	nrm_img.convert(Image.FORMAT_RGBA8)
	for x in SIZE:
		for y in SIZE:
			var n := nrm_img.get_pixel(x, y)
			n.a = 0.85
			nrm_img.set_pixel(x, y, n)
	nrm_img.generate_mipmaps()

	var ta := Terrain3DTextureAsset.new()
	ta.name = asset_name
	ta.albedo_texture = ImageTexture.create_from_image(alb_img)
	ta.normal_texture = ImageTexture.create_from_image(nrm_img)
	ta.uv_scale = uv_scale
	return ta
