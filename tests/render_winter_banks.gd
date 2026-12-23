extends SceneTree

const Board = preload("res://scripts/board_view.gd")
const Rules = preload("res://scripts/rules.gd")

func _initialize():
	run.call_deferred()

func run():
	if DisplayServer.get_name()=="headless":
		print("Snow mask pixel test requires a graphics display")
		quit()
		return
	var viewport := SubViewport.new()
	viewport.size = Vector2i(500,500)
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	Board.Palette.select_theme("christmas_joy")
	var view := Board.new()
	view.size = Vector2(550,550)
	viewport.add_child(view)
	var grid := Rules.empty_board(5)
	for x in [1,2,3]: grid[2][x]=2
	grid[1][2]=1
	view.show_settled(grid)
	await RenderingServer.frame_post_draw
	# Frame the actual shared path layers at exactly 100 pixels per cell.
	view.scale = Vector2.ONE * 100.0 / view.pitch
	view.position = -view.field.position * view.scale
	await RenderingServer.frame_post_draw
	var pressed := viewport.get_texture().get_image()
	view.winter.banks.hide()
	await RenderingServer.frame_post_draw
	var plain := viewport.get_texture().get_image()
	var failures := 0
	for y in 500:
		for x in 500:
			if y>=200 and y<300 and x>=100 and x<400: continue
			if pressed.get_pixel(x,y)!=plain.get_pixel(x,y): failures+=1
	# Upper bank faces away from the light. The lower slope catches it.
	for x in [110,199,200,250,299,300,390]:
		if pressed.get_pixel(x,207).r >= plain.get_pixel(x,207).r: failures+=1
		if pressed.get_pixel(x,292).r <= plain.get_pixel(x,292).r: failures+=1
		if pressed.get_pixel(x,250)!=plain.get_pixel(x,250): failures+=1
	print("Snow mask pixel failures: ",failures)
	viewport.queue_free()
	await process_frame
	quit(1 if failures else 0)
