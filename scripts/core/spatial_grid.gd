class_name SpatialGrid
extends RefCounted

var cell_size: float = 3.0
var _inv_cell: float = 1.0 / 3.0
var _cells: Dictionary = {}

func _init(size: float = 3.0) -> void:
	cell_size = maxf(size, 0.5)
	_inv_cell = 1.0 / cell_size

func clear() -> void:
	_cells.clear()

func _key(cx: int, cz: int) -> int:
	return ((cx + 32768) << 16) ^ (cz + 32768)

func insert(idx: int, pos: Vector3) -> void:
	var cx := int(floor(pos.x * _inv_cell))
	var cz := int(floor(pos.z * _inv_cell))
	var k := _key(cx, cz)
	if _cells.has(k):
		(_cells[k] as Array).append(idx)
	else:
		_cells[k] = [idx]

func query_radius(pos: Vector3, radius: float, positions: PackedVector3Array, out: Array[int]) -> void:
	out.clear()
	var r2 := radius * radius
	var min_x := int(floor((pos.x - radius) * _inv_cell))
	var max_x := int(floor((pos.x + radius) * _inv_cell))
	var min_z := int(floor((pos.z - radius) * _inv_cell))
	var max_z := int(floor((pos.z + radius) * _inv_cell))
	for cx in range(min_x, max_x + 1):
		for cz in range(min_z, max_z + 1):
			var k := _key(cx, cz)
			if not _cells.has(k):
				continue
			var bucket: Array = _cells[k]
			for item in bucket:
				var idx: int = item
				var p := positions[idx]
				var dx := p.x - pos.x
				var dz := p.z - pos.z
				if dx * dx + dz * dz <= r2:
					out.append(idx)

func query_nearest(pos: Vector3, max_range: float, positions: PackedVector3Array, alive: PackedByteArray) -> int:
	var best_idx := -1
	var best_d2 := max_range * max_range
	var min_x := int(floor((pos.x - max_range) * _inv_cell))
	var max_x := int(floor((pos.x + max_range) * _inv_cell))
	var min_z := int(floor((pos.z - max_range) * _inv_cell))
	var max_z := int(floor((pos.z + max_range) * _inv_cell))
	for cx in range(min_x, max_x + 1):
		for cz in range(min_z, max_z + 1):
			var k := _key(cx, cz)
			if not _cells.has(k):
				continue
			var bucket: Array = _cells[k]
			for item in bucket:
				var idx: int = item
				if alive[idx] == 0:
					continue
				var p := positions[idx]
				var dx := p.x - pos.x
				var dz := p.z - pos.z
				var d2 := dx * dx + dz * dz
				if d2 < best_d2:
					best_d2 = d2
					best_idx = idx
	return best_idx

func query_densest_cluster(origin: Vector3, max_range: float, cluster_radius: float, positions: PackedVector3Array, alive: PackedByteArray) -> int:
	var candidates: Array[int] = []
	query_radius(origin, max_range, positions, candidates)
	if candidates.is_empty():
		return -1
	var best_idx := candidates[0]
	var best_score := -1
	var r2 := cluster_radius * cluster_radius
	var step := maxi(1, candidates.size() / 18)
	for i in range(0, candidates.size(), step):
		var c_idx := candidates[i]
		if alive[c_idx] == 0:
			continue
		var cp := positions[c_idx]
		var score := 0
		for j in range(candidates.size()):
			var o_idx := candidates[j]
			if alive[o_idx] == 0:
				continue
			var op := positions[o_idx]
			var dx := op.x - cp.x
			var dz := op.z - cp.z
			if dx * dx + dz * dz <= r2:
				score += 1
		if score > best_score:
			best_score = score
			best_idx = c_idx
	return best_idx
