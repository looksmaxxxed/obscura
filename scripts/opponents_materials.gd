extends RefCounted

const SURFACE := preload("res://shaders/opponents_surface.gdshader")
const HOST_LAYER := 1 << 7
enum { CLOTH, LEATHER, SKIN, MASK, DARK, BRASS, IRON, PAPER, EYE, PUPIL, BONE, TONGUE, PATINA, NAIL, IRIS, HOOD,
		MOSS, BARK, ANTLER, AMBER, LEAF, LEAF_SHADE, EMBER }


static func make(cantor: bool, warden := false) -> Array[Material]:
	var colors: Array[String] = []
	colors.assign([
		"#30382a", "#504830", "#8c8a6c", "#c5ba91", "#080c08", "#a46d46", "#555c50",
		"#b4a57e", "#606e57", "#0b110d", "#b8aa82", "#49372e", "#486756", "#514a38", "#405143", "#29372e",
	] if cantor else [
		"#38352e", "#574530", "#605c49", "#706750", "#0b0b08", "#8c754b", "#777568",
		"#a69a7c", "#4b4d38", "#0a0c08", "#9b8867", "#3a2a23", "#4b5541", "#302c22", "#3b402c", "#29271f",
	])
	if cantor:
		colors.append_array(["#59623b", "#49402b", "#a29168", "#c08a36",
				"#626b49", "#39432c", "#e5af53"])
	elif not warden:
		colors[SKIN] = "#a39e85"
		colors[MASK] = "#9e9579"
		colors[EYE] = "#25271f"
		colors[IRIS] = "#72694a"
		colors[PUPIL] = "#040604"
	if warden:
		colors[CLOTH] = "#352c2e"
		colors[LEATHER] = "#594134"
		colors[BRASS] = "#b69a59"
		colors[PATINA] = "#66634b"
		colors[SKIN] = "#887f6a"
		colors[HOOD] = "#453c32"
	var materials: Array[Material] = []
	for index in colors.size():
		if cantor and index in [LEAF, LEAF_SHADE, EMBER]:
			var matte := StandardMaterial3D.new()
			matte.albedo_color = Color(colors[index])
			matte.roughness = 0.98
			matte.metallic_specular = 0.08
			matte.cull_mode = BaseMaterial3D.CULL_DISABLED
			if index == EMBER:
				matte.emission_enabled = true
				matte.emission = matte.albedo_color
				matte.emission_energy_multiplier = 0.65
			materials.append(matte)
			continue
		var material := ShaderMaterial.new()
		material.shader = SURFACE
		material.set_shader_parameter("base_color", Color(colors[index]))
		material.set_shader_parameter("material_kind", index)
		materials.append(material)
	return materials
