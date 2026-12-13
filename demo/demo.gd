extends Node2D

var world := RTSMapGenerator.new()
var seed_input := LineEdit.new()
var size_input := SpinBox.new()
var players := SpinBox.new()
var biome := OptionButton.new()
var density := SpinBox.new()
var symmetry := CheckButton.new()
var zoom := HSlider.new()
var preview := TextureRect.new()
var status := Label.new()
var dialog := FileDialog.new()
var map_image: Image
const COLORS := {"tree": Color("#176b35"), "stone": Color("#d5dce4"), "iron": Color("#ed8257"), "gold": Color("#ffcf45")}

func _ready() -> void:
	var ui := VBoxContainer.new()
	add_child(ui)
	ui.position = Vector2(18, 12)
	ui.size = Vector2(1000, 740)
	var heading := Label.new()
	heading.text = "RTS MAP GENERATOR  /  0.2"
	heading.add_theme_font_size_override("font_size", 26)
	ui.add_child(heading)
	var bar := HBoxContainer.new()
	ui.add_child(bar)
	seed_input.placeholder_text = "Seed (0 = random)"
	seed_input.custom_minimum_size.x = 145
	bar.add_child(seed_input)
	size_input.min_value = 104
	size_input.max_value = 512
	size_input.value = 104
	bar.add_child(size_input)
	players.min_value = 1
	players.max_value = 4
	players.value = 2
	bar.add_child(players)
	for biome_name in ["Grassland", "Desert", "Forest", "Snow"]:
		biome.add_item(biome_name)
	biome.select(0)
	bar.add_child(biome)
	density.min_value = 0.25
	density.max_value = 3.0
	density.step = 0.25
	density.value = 1.0
	bar.add_child(density)
	symmetry.text = "Symmetry (2/4)"
	bar.add_child(symmetry)
	var button := Button.new()
	button.text = "Generate"
	bar.add_child(button)
	button.pressed.connect(regenerate)
	var tools := HBoxContainer.new()
	ui.add_child(tools)
	var export_button := Button.new()
	export_button.text = "Export JSON"
	tools.add_child(export_button)
	export_button.pressed.connect(func(): dialog.popup_centered_ratio(0.7))
	var zoom_label := Label.new()
	zoom_label.text = "Zoom"
	tools.add_child(zoom_label)
	zoom.min_value = 1.0
	zoom.max_value = 3.0
	zoom.step = 0.1
	zoom.value = 1.0
	zoom.custom_minimum_size.x = 180
	tools.add_child(zoom)
	zoom.value_changed.connect(_resize_preview)
	ui.add_child(status)
	var legend := Label.new()
	legend.text = "Blue: spawn | Green: trees | Gray: stone | Orange: iron | Yellow: gold"
	ui.add_child(legend)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1000, 610)
	ui.add_child(scroll)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	scroll.add_child(preview)
	dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.filters = PackedStringArray(["*.json ; Map JSON"])
	dialog.current_file = "rts_map.json"
	add_child(dialog)
	dialog.file_selected.connect(_export)
	regenerate()

func regenerate() -> void:
	var start := Time.get_ticks_msec()
	world.map_tiles = int(size_input.value)
	world.biome = biome.get_item_text(biome.selected).to_lower()
	world.resource_density = density.value
	world.symmetric = symmetry.button_pressed
	world.generate(int(players.value), seed_input.text.to_int())
	var n := world.cell_count
	var palette: Array = {"grassland": ["#314d30", "#c5b49a"], "desert": ["#a77c46", "#f1d9a1"], "forest": ["#173c2c", "#a3b58b"], "snow": ["#647f91", "#f3f8ff"]}[world.biome]
	var low := Color(palette[0])
	var high := Color(palette[1])
	map_image = Image.create(n, n, false, Image.FORMAT_RGB8)
	for y in n:
		for x in n:
			map_image.set_pixel(x, y, low.lerp(high, clampf(world.heights[y*n+x]/22.0, 0.0, 1.0)))
	for deposit in world.resource_nodes:
		_mark(deposit.position, COLORS[deposit.kind], 1)
	for spawn in world.spawn_points:
		_mark(spawn, Color.DEEP_SKY_BLUE, 2)
	preview.texture = ImageTexture.create_from_image(map_image)
	_resize_preview(zoom.value)
	status.text = "Seed: %s | %s x %s | Players: %s | Deposits: %s | %s ms" % [world.seed_value, world.map_tiles, world.map_tiles, int(players.value), world.resource_nodes.size(), Time.get_ticks_msec()-start]
	if world.symmetric and int(players.value) not in [2, 4]:
		status.text += " | Symmetry requires 2 or 4 players"

func _mark(pos: Vector3, color: Color, radius: int) -> void:
	var n := world.cell_count
	var center := Vector2i(roundi(pos.x/world.tile_size + world.map_tiles*0.5), roundi(pos.z/world.tile_size + world.map_tiles*0.5))
	for y in range(-radius, radius+1):
		for x in range(-radius, radius+1):
			var p := center + Vector2i(x,y)
			if p.x >= 0 and p.y >= 0 and p.x < n and p.y < n and x*x+y*y <= radius*radius:
				map_image.set_pixel(p.x,p.y,color)

func _resize_preview(value: float) -> void:
	preview.custom_minimum_size = Vector2.ONE * 600.0 * value

func _export(path: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		status.text = "Export failed: " + str(FileAccess.get_open_error())
		return
	file.store_string(JSON.stringify(world.to_dictionary()))
	file.close()
	status.text = "Exported: " + path
