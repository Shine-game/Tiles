extends Node2D

# A theme-supplied underlay belongs to occupied cells only, including captures.
var cells: Array[Vector2i] = []
var texture: Texture2D

func configure(grid: Array, artwork: Texture2D) -> void:
	texture = artwork
	cells.clear()
	for y in range(grid.size()):
		for x in range(grid[y].size()):
			if grid[y][x] != 0: cells.append(Vector2i(x,y))
	visible = texture != null
	queue_redraw()

func _draw() -> void:
	if texture == null: return
	for cell: Vector2i in cells:
		draw_texture_rect(texture, Rect2(Vector2(cell), Vector2.ONE), false)
