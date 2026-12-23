extends SceneTree

const Assets = preload("res://scripts/pattern/asset_library.gd")
const Rules = preload("res://scripts/rules.gd")
const Themes = preload("res://scripts/pattern/theme_registry.gd")
const Presenter = preload("res://scripts/pattern/sprite_presenter.gd")
const THEME := "christmas_joy"
const SNOW := "res://assets/themes/christmas_joy/sprites/tier1/christmas_joy_tier1_snow_color"
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error(description)

func run() -> void:
	var game = load("res://main.tscn").instantiate()
	game.session_enabled = false
	root.add_child(game)
	for n: int in [9, 11]:
		game._select_theme("vines")
		game.requested_size = n
		game._reset()
		game.theme_games.erase(THEME)
		game._select_theme(THEME)
		var view = game.board_view
		check(view.snow_floor.visible and view.snow_floor.texture.get_size()==Vector2(2295,2295), "Full snow board artwork loads")
		check(view.snow_floor.size.is_equal_approx(view.field.size), "Snow fills the frame at size %d" % n)
		var board := Rules.empty_board(n)
		for position: int in range(1, 6):
			board[1][position] = 1
			board[position][7] = 2
		# A 2×2 block previously inherited a purple Vines flower.
		for y: int in [4, 5]:
			for x: int in [2, 3]:
				board[y][x] = 1
		view.animate_growth(Rules.empty_board(n), board)
		check(view.winter.bank_ink.get_shader_parameter("revealing"), "Snow follows the reveal clock")
		view.advance_growth(100.0)
		check(not view.winter.bank_ink.get_shader_parameter("revealing"), "Snow settles with artwork")
		check(not view.occupied_platform.visible and view.surface_depth()==0, "Snow has no raised slab")
		check(view._point(Vector2.ZERO).is_equal_approx(view.field.position), "Artwork reaches the ice opening")
		check(view.board_frame.material.get_shader_parameter("occupied")==view.occupied_platform.mask_texture, "Ice rim follows board occupancy")
		check(view.winter.banks.get_index()<view.winter.buildings.get_index(), "Roof artwork sits above compression")
		check(view.tier1_layer.diagnostics.is_empty(), str(view.tier1_layer.diagnostics))
		check(view.junction_layer.diagnostics.is_empty(), str(view.junction_layer.diagnostics))
		check(view.tier1_layer.z_index > view.occupied_platform.z_index, "Snow paths draw above the platform")
		check(view.tier1_layer.plans.size() == 24, "Straight lines and the block use both halves of every snow connection")
		for id: String in view.tier1_layer.plans:
			var color := id.get_slice("/", 1)
			var expected := SNOW + color + ("_02.png" if color == "1" else "_01.png")
			var sprite = view.tier1_layer.presenter.renderer.nodes.get(Presenter.ROOT + "/" + id + "/base")
			check(view.tier1_layer.plans[id].base.image_path == expected and sprite != null and sprite.visible and sprite.texture == Assets.texture(expected), "Connected cells show the supplied snow texture")
		check(view.junction_layer.specs.size() == 8, "Four line endings use cores and four block corners use bends")
		check(view.junction_layer.specs.keys().filter(func(id: String): return id.ends_with("/core")).size() == 4, "Bends never retain endpoint cores")
		check(not view.construction_state.records.keys().any(func(id: String): return id.begins_with("vines/center/")), "Snow junctions have no inherited Vines leaves")
		check(view.pattern.flowers.is_empty() and view.pattern.links.is_empty() and (view.vines_formations == null or not view.vines_formations.visible), "Christmas does not schedule Vines flowers or links")
		var profile := Themes.profile(THEME)
		check(view.board_frame.artwork_texture() == Assets.texture(profile.frame.texture) and view.board_frame.is_present(), "Christmas displays the ice frame")
		var background := Assets.texture(profile.environment.background)
		check(background != null and background.get_size() == Vector2(1080, 1650), "The snowy background loads")
	var Topology = load("res://scripts/pattern/topology.gd")
	for color in [1, 2]:
		for mask in range(16):
			var board := Rules.empty_board(9)
			var cell := Vector2i(4,4)
			board[4][4] = color
			for direction in range(4):
				if mask & (1 << direction):
					var neighbor: Vector2i = cell + Topology.DIRECTIONS[direction]
					board[neighbor.y][neighbor.x] = color
			game.board_view.show_settled(board)
			var shape: String = Topology.shape(mask)
			var role: String = "core" if shape in ["isolated", "endpoint"] else shape
			var id := "junction/christmas_joy/%d/4/4/%s" % [color,role]
			var specs: Dictionary = game.board_view.junction_layer.specs
			check(game.board_view.junction_layer.diagnostics.is_empty(), "Every connection mask is supported")
			if shape == "straight":
				check(not specs.has(id), "Straight middles have no core or junction overlay")
			elif role == "core":
				check(specs.has(id) and specs[id].asset == Assets.texture("res://assets/themes/christmas_joy/sprites/tier1/christmas_joy_tier1_end_color%d_01.png"%color), "Single cells and open ends retain their original cores")
			else:
				var variant := 2 if color == 2 and mask in [9,12] else 1
				var expected := "res://assets/themes/christmas_joy/sprites/tier1/christmas_joy_tier1_%s_color%d_%02d.png"%[shape,color,variant]
				check(specs.has(id) and specs[id].asset == Assets.texture(expected), "Mask %d chooses the correct handed artwork"%mask)
				if specs.has(id):
					var matrix: Transform2D = specs[id].source_transform
					check((matrix*Vector2(127,127)).is_equal_approx(Vector2(4.5,4.5)), "Junction center matches the square center")
					var source_mask: int = 12 if variant == 2 else (6 if shape == "bend" else (14 if shape == "t" else 15))
					var turns := roundi(rad_to_deg(matrix.get_rotation())/90)
					check(Topology.rotate_mask(source_mask,turns) == mask, "Artwork ports rotate to match connections")
	var underlay := Assets.texture(Themes.profile(THEME).occupied_background)
	check(underlay != null and underlay.get_size() == Vector2(1254,1254), "Original snow texture loads at full resolution")
	for capture in [false,true]:
		var sparse := Rules.empty_board(9)
		sparse[4][4] = 1
		game.board_view.complete_background = capture
		game.board_view.show_settled(sparse)
		var background = game.board_view.occupied_background
		check(background != null and background.visible and background.texture == underlay and background.cells == [Vector2i(4,4)], "Only occupied squares receive an underlay, even in a gallery capture")
		check(background.z_index == game.board_view.occupied_platform.z_index and background.get_index() > game.board_view.occupied_platform.get_index(), "Underlay covers the platform face beneath the artwork")
		check(background.transform.is_equal_approx(game.board_view._sprite_view_transform()), "Underlay follows grid scale and placement")
	game._select_theme("vines")
	check(game.board_view.board_frame.material==null and game.board_view.surface_depth()>0, "Vines restores the regular frame and depth")
	check(not game.board_view.snow_floor.visible, "Vines restores its original board floor")
	check(not game.board_view.occupied_background.visible, "Other themes do not inherit the snow underlay")
	game.sounds.deactivate()
	game.queue_free()
	await process_frame
	print("Christmas artwork: %d failures" % failures)
	quit(1 if failures else 0)
