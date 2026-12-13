extends Node2D
var world := RTSMapGenerator.new()
var seed_input := LineEdit.new()
var size_input := SpinBox.new()
var players := SpinBox.new()
var preview := Sprite2D.new()
var status := Label.new()

func _ready() -> void:
	add_child(preview)
	preview.centered = false
	preview.z_index = -1
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview.position = Vector2(150, 95)
	var bar := HBoxContainer.new()
	add_child(bar)
	bar.position = Vector2(12, 12)
	seed_input.placeholder_text = "Seed (0 = random)"
	seed_input.custom_minimum_size.x = 160
	bar.add_child(seed_input)
	size_input.min_value = 104
	size_input.max_value = 512
	size_input.value = 104
	bar.add_child(size_input)
	players.min_value = 1
	players.max_value = 4
	players.value = 2
	bar.add_child(players)
	var button := Button.new()
	button.text = "Generate"
	bar.add_child(button)
	button.pressed.connect(regenerate)
	add_child(status)
	status.position = Vector2(12, 52)
	regenerate()

func regenerate() -> void:
	world.map_tiles = int(size_input.value)
	world.generate(int(players.value), seed_input.text.to_int())
	var n := world.cell_count
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y in n:
		for x in n:
			var h := world.heights[y*n+x]
			img.set_pixel(x,y,Color("#314d30").lerp(Color("#c5b49a"),clampf(h/22.0,0.0,1.0)))
	preview.texture = ImageTexture.create_from_image(img)
	preview.scale = Vector2.ONE * 600.0 / n
	status.text = "Seed: %s | Tiles: %s | Players: %s | Deposits: %s" % [world.seed_value,world.map_tiles,players.value,world.resource_nodes.size()]
	queue_redraw()

func _draw() -> void:
	var colors := {"tree":Color.DARK_GREEN,"stone":Color.LIGHT_GRAY,"iron":Color.CORAL,"gold":Color.GOLD}
	for deposit in world.resource_nodes:
		draw_circle(to_preview(deposit.position),4.0,colors[deposit.kind])
	for spawn in world.spawn_points:
		draw_circle(to_preview(spawn),6.0,Color.DEEP_SKY_BLUE)

func to_preview(pos: Vector3) -> Vector2:
	var extent := world.map_tiles * world.tile_size
	return Vector2(150,95) + (Vector2(pos.x,pos.z)/extent + Vector2.ONE*0.5)*600.0
