class_name FlowerMesh
extends RefCounted
## Moita de 4 flores: haste fina + corola de 5 petalas (miolo amarelo no centro).
## Marcas na cor do vertice: r = 0 haste, 1 flor; g = 1 no miolo.
static func build() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	for k in 4:
		var base := Vector3(rng.randf_range(-0.12, 0.12), 0.0, rng.randf_range(-0.12, 0.12))
		var hgt := rng.randf_range(0.38, 0.62)
		var top := base + Vector3(rng.randf_range(-0.04, 0.04), hgt, rng.randf_range(-0.04, 0.04))
		var side := Vector3(0.008, 0.0, 0.0).rotated(Vector3.UP, rng.randf() * TAU)
		for v in [base - side, base + side, top]:
			st.set_color(Color(0, 0, 0))
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
		var r := rng.randf_range(0.07, 0.1)
		# Corola inclinada (0,8 a 1,2 rad): deitada, ela some vista da altura dos olhos.
		var tilt := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3(1, 0, 0), rng.randf_range(0.8, 1.2))
		var a0 := rng.randf() * TAU
		for p in 5:
			var a := a0 + TAU * p / 5.0
			var e1 := tilt * Vector3(cos(a - 0.38), 0.0, sin(a - 0.38)) * r
			var e2 := tilt * Vector3(cos(a + 0.38), 0.0, sin(a + 0.38)) * r
			var cols := [Color(1, 1, 0), Color(1, 0, 0), Color(1, 0, 0)]
			var vs := [top, top + e1, top + e2]
			for i in 3:
				st.set_color(cols[i])
				st.set_normal((tilt * Vector3.UP + Vector3.UP).normalized())
				st.add_vertex(vs[i])
	return st.commit()
