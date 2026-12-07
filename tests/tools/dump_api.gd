extends SceneTree
# Lista metodos e propriedades das classes do Terrain3D (referencia local da API 1.1.0).
func _init() -> void:
	for cls in ["Terrain3D", "Terrain3DData", "Terrain3DRegion", "Terrain3DCollision", "Terrain3DInstancer", "Terrain3DMaterial", "Terrain3DAssets"]:
		print("## ", cls, " (", ClassDB.get_parent_class(cls), ")")
		var names: Array = []
		for m in ClassDB.class_get_method_list(cls, true):
			var args: Array = []
			for a in m.args:
				args.append(a.name)
			names.append("  " + m.name + "(" + ", ".join(args) + ")")
		names.sort()
		print("\n".join(names))
		var props: Array = []
		for p in ClassDB.class_get_property_list(cls, true):
			if p.usage & PROPERTY_USAGE_EDITOR:
				props.append(p.name)
		print("  props: ", ", ".join(props))
		var consts: Array = ClassDB.class_get_integer_constant_list(cls, true)
		print("  consts: ", ", ".join(consts))
	quit()
