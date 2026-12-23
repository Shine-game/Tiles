extends SceneTree

const Assets = preload("res://scripts/pattern/asset_library.gd")
const Rules = preload("res://scripts/rules.gd")
const Themes = preload("res://scripts/pattern/theme_registry.gd")
const Presenter = preload("res://scripts/pattern/sprite_presenter.gd")
const THEME := "christmas_joy"
const Art = preload("res://scripts/winter_art.gd")
const Topology = preload("res://scripts/pattern/topology.gd")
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
		check(view.tier1_layer.plans.size() == 8, "Four red connections have two halves each")
		for id: String in view.tier1_layer.plans:
			var sprite = view.tier1_layer.presenter.renderer.nodes.get(Presenter.ROOT + "/" + id + "/base")
			check(sprite != null and sprite.is_visible_in_tree() and sprite.material==null and sprite.texture == Art.TEXTURES.path_half, "Shared layer shows the snow path")
		check(view.junction_layer.specs.size() == 2 and view.junction_layer.is_visible_in_tree(), "Only two open ends need extra halves")
		check(not view.construction_state.records.keys().any(func(id: String): return id.begins_with("vines/center/")), "Snow junctions have no inherited Vines leaves")
		check(view.pattern.flowers.is_empty() and view.pattern.links.is_empty() and (view.vines_formations == null or not view.vines_formations.visible), "Christmas does not schedule Vines flowers or links")
		var profile := Themes.profile(THEME)
		check(view.board_frame.artwork_texture() == Assets.texture(profile.frame.texture) and view.board_frame.is_present(), "Christmas displays the ice frame")
		var background := Assets.texture(profile.environment.background)
		check(background != null and background.get_size() == Vector2(1080, 1650), "The snowy background loads")
	check_promotion(game.board_view)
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
			if color == 1 or shape == "straight":
				check(not specs.has(id), "No junction overlay on green mockups or straight middles")
				continue
			var key: String = {"isolated":"woodpile","endpoint":"path_half","bend":"path_bend","t":"path_tee","cross":"path_cross"}[shape]
			check(specs.has(id) and specs[id].asset == Art.TEXTURES[key], "Correct artwork for mask %d"%mask)
			if specs.has(id):
				var matrix: Transform2D = specs[id].source_transform
				check((matrix*Vector2(127,127)).is_equal_approx(Vector2(4.5,4.5)), "Junction center matches the square center")
				var source_mask: int = 2 if shape=="endpoint" else Topology.canonical(mask).mask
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

func check_promotion(view):
	var before := Rules.empty_board(9)
	before[3][3]=2
	before[3][4]=2
	before[4][3]=2
	view.show_settled(before)
	var nodes: Dictionary = view.tier1_layer.presenter.renderer.nodes
	var arm_id := Presenter.ROOT + "/christmas_joy/2/3/3/3/4/base"
	var bend_id := "junction/christmas_joy/2/3/3/bend"
	var arm: Sprite2D = nodes[arm_id]
	var bend: Sprite2D = view.junction_layer.renderer.nodes[bend_id]
	var original := arm.global_transform
	var after := before.duplicate(true)
	after[4][4]=2
	view.animate_growth(before,after)
	for delta in [0.0,0.38,0.4,100.0]:
		view.advance_growth(delta)
		check(nodes.get(arm_id)==arm and arm.is_visible_in_tree() and arm.material==null and arm.global_transform.is_equal_approx(original), "Existing path remains fixed and unmasked")
		check(view.junction_layer.renderer.nodes.get(bend_id)==bend and bend.is_visible_in_tree() and bend.material==null, "Existing bend remains beneath the village")
		check(view.tier1_layer.plans.size()==4 and view.winter.plots.size()==4, "No extra path arms under the square")
	var saved: Array = view.winter.snapshot()
	view.winter.restore(JSON.parse_string(JSON.stringify(saved)))
	view.show_settled(after,true)
	check(view.tier1_layer.plans.size()==4, "Restored village retains original path ports")
	view.show_settled(before,true)
	check(view.winter.plots.is_empty() and view.tier1_layer.plans.size()==4, "Undo exposes the original path")
