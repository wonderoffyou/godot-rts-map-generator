extends RefCounted
class_name RTSMapGenerator
## Rastgele harita üretimi: yükseklik alanı, tükenebilir kaynak yatakları
## (orman, taş, demir, altın) ve başlangıç noktaları.
## Tüm konumlar dünya koordinatıdır (metre).

var biome: String = "grassland"
var resource_density: float = 1.0
var symmetric: bool = false
var seed_value: int = 0
var map_tiles: int = 104
var tile_size: float = 2.0
var cell_count: int = 105
var deposit_rules := {
	"tree": {"clusters": [36, 55], "amount": [220, 520], "radius": 7.0, "trees_per_100": 2.2},
	"stone": {"clusters": [16, 24], "amount": [420, 980], "radius": 2.0},
	"iron": {"clusters": [8, 13], "amount": [240, 620], "radius": 2.0},
	"gold": {"clusters": [4, 8], "amount": [180, 420], "radius": 2.0},
}
var heights: PackedFloat32Array = PackedFloat32Array()
var spawn_points: Array[Vector3] = []
var resource_nodes: Array[RTSMapDeposit] = []

var _noise := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
var _scatter := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()


func generate(player_count: int, map_seed: int = 0) -> void:
	map_tiles = clampi(map_tiles, 104, 512)
	tile_size = clampf(tile_size, 2.0, 8.0)
	cell_count = map_tiles + 1
	player_count = clampi(player_count, 1, 4)
	seed_value = map_seed if map_seed != 0 else randi()
	_rng.seed = seed_value
	_noise.seed = seed_value
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.011
	_noise.fractal_octaves = 3

	_detail.seed = seed_value + 991
	_detail.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_detail.frequency = 0.055
	_detail.fractal_octaves = 2

	_scatter.seed = seed_value + 4211
	_scatter.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_scatter.frequency = 0.028
	_scatter.fractal_octaves = 2

	_place_spawns(player_count)
	_build_heights()
	_flatten_spawns()
	if symmetric and player_count in [2, 4]:
		_symmetrize_heights()
	_scatter_resources()
	if symmetric and player_count in [2, 4]:
		_symmetrize_resources()


func _place_spawns(player_count: int) -> void:
	spawn_points.clear()
	var radius := map_tiles * tile_size * (68.0 / 208.0)
	var start_angle := -PI / 2.0
	for i in player_count:
		var angle := start_angle + TAU * float(i) / float(player_count)
		spawn_points.append(Vector3(cos(angle) * radius, 0.0, sin(angle) * radius))


func _build_heights() -> void:
	var n := cell_count
	heights.resize(n * n)
	var half := (n - 1) * 0.5
	var hills := FastNoiseLite.new()
	hills.seed = seed_value + 8081
	hills.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	hills.frequency = 0.024
	hills.fractal_octaves = 4
	hills.fractal_gain = 0.55

	for iz in n:
		for ix in n:
			var wx := (float(ix) - half) * tile_size
			var wz := (float(iz) - half) * tile_size
			var h := (_noise.get_noise_2d(wx, wz) * 0.5 + 0.5) * 9.0 - 3.4
			h += _detail.get_noise_2d(wx, wz) * 0.55
			var hill := hills.get_noise_2d(wx, wz) * 0.5 + 0.5
			h += pow(hill, 1.7) * 7.5
			match biome:
				"desert": h *= 0.65
				"snow": h *= 1.15
				"forest": h *= 0.85

			# Harita kenarında doğal dağ kuşağı: oyuncuları içeride tutar.
			var edge := maxf(absf(wx), absf(wz))
			var rim := smoothstep((map_tiles * tile_size * 0.5 - 6.0)-8.0, (map_tiles * tile_size * 0.5 - 6.0)+4.0, edge)
			var ridge := 1.0 - absf(_detail.get_noise_2d(wx * 1.7, wz * 1.7))
			h += rim * (13.0 + ridge * 14.0)

			heights[iz * n + ix] = h


func _flatten_spawns() -> void:
	var n := cell_count
	var half := (n - 1) * 0.5
	var inner := 24.0
	var outer := 38.0
	for spawn in spawn_points:
		var center_h := height_at(spawn.x, spawn.z)
		for iz in range(maxi(0, floori((spawn.z - outer) / tile_size + half)), mini(n, ceili((spawn.z + outer) / tile_size + half) + 1)):
			for ix in range(maxi(0, floori((spawn.x - outer) / tile_size + half)), mini(n, ceili((spawn.x + outer) / tile_size + half) + 1)):
				var wx := (float(ix) - half) * tile_size
				var wz := (float(iz) - half) * tile_size
				var d := Vector2(wx - spawn.x, wz - spawn.z).length()
				if d > outer:
					continue
				var t := smoothstep(outer, inner, d)
				heights[iz * n + ix] = lerpf(heights[iz * n + ix], center_h, t)


func _scatter_resources() -> void:
	resource_nodes.clear()
	var next_seed := seed_value * 31 + 17
	_ensure_spawn_resources()
	var limit := (map_tiles * tile_size * 0.5 - 6.0)-7.0

	for kind in ["tree", "stone", "iron", "gold"]:
		var rule: Dictionary = deposit_rules[kind]
		var range_cfg: Array = rule["clusters"]
		var count := roundi(_rng.randi_range(int(range_cfg[0]), int(range_cfg[1])) * clampf(resource_density, 0.25, 3.0))
		if kind == "tree":
			if biome == "forest":
				count = roundi(count * 1.5)
			elif biome == "desert":
				count = roundi(count * 0.5)
		var amount_cfg: Array = rule["amount"]
		var radius := float(rule["radius"])
		var placed := nodes_of_kind(kind).size()
		var guard := 0

		while placed < count and guard < count * 60:
			guard += 1
			var wx := _rng.randf_range(-limit,limit)
			var wz := _rng.randf_range(-limit,limit)
			if kind!="tree":
				wx = snappedf(wx,tile_size)
				wz = snappedf(wz,tile_size)
				if not footprint_ok(Vector3(wx,0,wz),Vector2i(2,2)):
					continue

			# Oyuncuların başlangıç alanını boş bırak.
			if _near_spawn(wx, wz, 22.0):
				continue
			# Başka bir yatakla fazla iç içe geçmesin.
			if _too_close_to_node(wx, wz, 9.0):
				continue
			# Ağaçlar her yerde, madenler daha çok yüksek/engebeli arazide.
			var ground := height_at(wx, wz)
			match kind:
				"tree":
					if not _is_buildable_ground(wx, wz) or ground > 12.0:
						continue
				"stone":
					if ground > 18.0 and _rng.randf() > 0.6:
						continue
				"iron", "gold":
					if ground < 1.5 and _rng.randf() > 0.35:
						continue
			# Kaynak yoğunluğu gürültüsü: her yerde aynı sıklıkta olmasın.
			var density := _scatter.get_noise_2d(wx, wz) * 0.5 + 0.5
			if density < 0.32 and _rng.randf() > 0.25:
				continue

			var node := RTSMapDeposit.new()
			var amount := _rng.randf_range(float(amount_cfg[0]), float(amount_cfg[1]))
			node.configure(kind, Vector3(wx, ground, wz), amount, radius, next_seed)
			next_seed += 1
			resource_nodes.append(node)
			placed += 1

## Reserve a buildable stone and iron site before scattering the other deposits.
func _ensure_spawn_resources() -> void:
	var next_seed := seed_value * 71 + 5
	for spawn in spawn_points:
		var inward := Vector2(-spawn.x,-spawn.z).angle()
		for kind in ["tree","stone","iron"]:
			var rule: Dictionary = deposit_rules[kind]
			var offset: float = {"tree":-0.95,"stone":0.85,"iron":0.0}[kind]
			var distance: float = {"tree":29.0,"stone":30.0,"iron":37.0}[kind]
			for attempt in 72:
				var angle := inward+offset+0.17*ceilf(attempt/2.0)*(-1 if attempt%2 else 1)
				var xy := (Vector2(spawn.x,spawn.z)+Vector2.from_angle(angle)*(distance-6.0*(attempt/36))).snapped(Vector2.ONE*tile_size)
				if _too_close_to_node(xy.x,xy.y,11.0):
					continue
				var pos := Vector3(xy.x,height_at(xy.x,xy.y),xy.y)
				if not footprint_ok(pos,Vector2i(2,2)):
					continue
				var node := RTSMapDeposit.new()
				node.configure(kind,pos,_rng.randf_range(rule.amount[0],rule.amount[1]),rule.radius,next_seed)
				resource_nodes.append(node)
				next_seed += 1
				break


func _too_close_to_node(wx: float, wz: float, radius: float) -> bool:
	for node in resource_nodes:
		var dx := node.position.x - wx
		var dz := node.position.z - wz
		if dx * dx + dz * dz < radius * radius:
			return true
	return false


func _is_buildable_ground(wx: float, wz: float) -> bool:
	var h := height_at(wx, wz)
	var slope := absf(height_at(wx + 2.0, wz) - h) + absf(height_at(wx, wz + 2.0) - h)
	return h < 15.0 and slope < 1.5


func _near_spawn(wx: float, wz: float, radius: float) -> bool:
	for spawn in spawn_points:
		if Vector2(wx - spawn.x, wz - spawn.z).length() < radius:
			return true
	return false


## Dünya konumundaki zemin yüksekliği (bilineer örnekleme).
func height_at(wx: float, wz: float) -> float:
	var n := cell_count
	var half := (n - 1) * 0.5
	var fx := wx / tile_size + half
	var fz := wz / tile_size + half
	fx = clampf(fx, 0.0, float(n - 1) - 0.001)
	fz = clampf(fz, 0.0, float(n - 1) - 0.001)
	var x0 := int(floor(fx))
	var z0 := int(floor(fz))
	var tx := fx - float(x0)
	var tz := fz - float(z0)
	var h00 := heights[z0 * n + x0]
	var h10 := heights[z0 * n + x0 + 1]
	var h01 := heights[(z0 + 1) * n + x0]
	var h11 := heights[(z0 + 1) * n + x0 + 1]
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)


func slope_at(wx: float, wz: float) -> float:
	var h := height_at(wx, wz)
	return absf(height_at(wx + 2.0, wz) - h) + absf(height_at(wx, wz + 2.0) - h)


## Bir binanın ayak izinin tamamı yerleştirilebilir mi?
func footprint_ok(center: Vector3, tiles: Vector2i) -> bool:
	var half_w := float(tiles.x) * tile_size * 0.5
	var half_d := float(tiles.y) * tile_size * 0.5
	var limit := (map_tiles * tile_size) * 0.5 - 8.0
	if absf(center.x) + half_w > limit or absf(center.z) + half_d > limit:
		return false
	var samples := 5
	for i in samples:
		for j in samples:
			var px := center.x - half_w + float(i) / float(samples - 1) * half_w * 2.0
			var pz := center.z - half_d + float(j) / float(samples - 1) * half_d * 2.0
			if slope_at(px, pz) > 2.8:
				return false
			if height_at(px, pz) > 14.0:
				return false
	return true


func spawn_height(index: int) -> float:
	return height_at(spawn_points[index].x, spawn_points[index].z)


## Belirli türde, tükenmemiş en yakın kaynak yatağını döndürür.
func nearest_node(pos: Vector3, kind: String, radius: float) -> RTSMapDeposit:
	var best: RTSMapDeposit = null
	var best_distance := radius * radius
	for node in resource_nodes:
		if node.depleted or node.kind != kind:
			continue
		var distance := pos.distance_squared_to(node.position)
		if distance < best_distance:
			best_distance = distance
			best = node
	return best


## One deposit occupies exactly one 2×2 mining site.
func node_inside(center: Vector3, tiles: Vector2i, kind: String) -> RTSMapDeposit:
	if tiles!=Vector2i(2,2):
		return null
	for node in resource_nodes:
		if not node.depleted and node.kind==kind and is_equal_approx(node.position.x,center.x) and is_equal_approx(node.position.z,center.z):
			return node
	return null


func overlaps_mineral(center: Vector3, tiles: Vector2i) -> bool:
	var bounds := Vector2(tiles+Vector2i(2,2))*tile_size*0.5
	for node in resource_nodes:
		if node.kind!="tree" and not node.depleted and absf(node.position.x-center.x)<bounds.x and absf(node.position.z-center.z)<bounds.y:
			return true
	return false


func nodes_of_kind(kind: String) -> Array[RTSMapDeposit]:
	var result: Array[RTSMapDeposit] = []
	for node in resource_nodes:
		if node.kind == kind:
			result.append(node)
	return result


func total_amount(kind: String) -> float:
	var total := 0.0
	for node in resource_nodes:
		if node.kind == kind:
			total += node.amount
	return total

## Rotational symmetry for two or four players.
func _symmetrize_heights() -> void:
	var n := cell_count
	var original := heights.duplicate()
	for z in n:
		for x in n:
			var a := z * n + x
			var b := (n - 1 - z) * n + (n - 1 - x)
			var h := (original[a] + original[b]) * 0.5
			if spawn_points.size() == 4:
				h = (original[a] + original[b] + original[x * n + n - 1 - z] + original[(n - 1 - x) * n + z]) * 0.25
			heights[a] = h

func _symmetrize_resources() -> void:
	var original := resource_nodes.duplicate()
	resource_nodes.clear()
	var count := spawn_points.size()
	for deposit in original:
		var pos := Vector2(deposit.position.x, deposit.position.z)
		var orbit: Array[Vector2] = []
		var valid := true
		for i in count:
			var q := pos.rotated(TAU * float(i) / count).snapped(Vector2.ONE * tile_size)
			if _near_spawn(q.x, q.y, 22.0) or _too_close_to_node(q.x, q.y, 9.0):
				valid = false
				break
			if not footprint_ok(Vector3(q.x, 0, q.y), Vector2i(2, 2)):
				valid = false
				break
			for other in orbit:
				if q.distance_to(other) < 9.0:
					valid = false
			orbit.append(q)
		if not valid:
			continue
		for q in orbit:
			var node := RTSMapDeposit.new()
			node.configure(deposit.kind, Vector3(q.x, height_at(q.x, q.y), q.y), deposit.amount, deposit.radius, deposit.seed_value)
			resource_nodes.append(node)

func to_dictionary() -> Dictionary:
	var starts: Array = []
	var deposits: Array = []
	for pos in spawn_points:
		starts.append([pos.x, height_at(pos.x, pos.z), pos.z])
	for node in resource_nodes:
		deposits.append({"kind": node.kind, "position": [node.position.x, node.position.y, node.position.z], "amount": node.amount, "radius": node.radius, "seed": node.seed_value})
	return {"schema_version": 1, "seed": seed_value, "map_tiles": map_tiles, "tile_size": tile_size, "cell_count": cell_count, "biome": biome, "resource_density": resource_density, "symmetric": symmetric and spawn_points.size() in [2, 4], "heights": Array(heights), "spawn_points": starts, "deposits": deposits}
