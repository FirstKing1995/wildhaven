class_name FrameStats
extends RefCounted
## Guarda tempos de quadro para calcular media, 1% minimo e pior quadro.

var times_ms: PackedFloat32Array = PackedFloat32Array()


func add(ms: float) -> void:
	times_ms.append(ms)


func clear() -> void:
	times_ms.clear()


func summary() -> Dictionary:
	if times_ms.is_empty():
		return {}
	var sorted := times_ms.duplicate()
	sorted.sort()
	var total := 0.0
	for t in sorted:
		total += t
	var avg := total / sorted.size()
	var p99: float = sorted[mini(sorted.size() - 1, int(sorted.size() * 0.99))]
	var over50 := 0
	for t in sorted:
		if t > 50.0:
			over50 += 1
	return {
		"frames": sorted.size(),
		"fps_avg": snappedf(1000.0 / avg, 0.1),
		"fps_1pct_low": snappedf(1000.0 / p99, 0.1),
		"frame_ms_avg": snappedf(avg, 0.01),
		"frame_ms_p99": snappedf(p99, 0.01),
		"frame_ms_worst": snappedf(sorted[sorted.size() - 1], 0.01),
		"frames_over_50ms": over50,
	}
