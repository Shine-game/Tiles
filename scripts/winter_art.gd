extends RefCounted

const TEXTURES = {
	"porch": preload("res://assets/themes/christmas_joy/village/W06_veranda_west_255.png"),
	"path_half": preload("res://assets/themes/christmas_joy/village/W02_half_path_soft_snow_255.webp"),
	"path_bend": preload("res://assets/themes/christmas_joy/village/W04_bend_soft_snow_255.webp"),
	"path_tee": preload("res://assets/themes/christmas_joy/village/W04_T_soft_snow_255.webp"),
	"path_cross": preload("res://assets/themes/christmas_joy/village/W04_X_soft_snow_255.webp"),
	"vertex_straight": preload("res://assets/themes/christmas_joy/village/vertex_fence_straight_combined_255.png"),
	"vertex_outside_corner": preload("res://assets/themes/christmas_joy/village/vertex_fence_outside_corner_combined_255.png"),
	"vertex_inside_corner": preload("res://assets/themes/christmas_joy/village/vertex_fence_inside_corner_combined_255.png"),
	"vertex_diagonal": preload("res://assets/themes/christmas_joy/village/vertex_fence_diagonal_combined_255.png"),
	"packed_yard_floor": preload("res://assets/themes/christmas_joy/village/W09_packed_yard_floor_255.png"),
	"house_north": preload("res://assets/themes/christmas_joy/village/W06_north_house_clean_255.png"),
	"house_south": preload("res://assets/themes/christmas_joy/village/W06_south_house_clean_255.png"),
	"house_north_centered": preload("res://assets/themes/christmas_joy/village/W06_north_centered_255.png"),
	"house_south_centered": preload("res://assets/themes/christmas_joy/village/W06_south_centered_255.png"),
	"bulb_glow": preload("res://assets/themes/christmas_joy/village/W10_bulb_glow_48.png"),
	"bulb_fill": preload("res://assets/themes/christmas_joy/village/W10_bulb_fill_48.png"),
	"bulb_housing": preload("res://assets/themes/christmas_joy/village/W10_bulb_housing_48.png"),
	"woodpile": preload("res://assets/themes/christmas_joy/village/W11_snowy_woodpile_255.png"),
	"woodpile_closed_half": preload("res://assets/themes/christmas_joy/village/W11_snowbank_closed_half_255.png"),
	"woodpile_open_half": preload("res://assets/themes/christmas_joy/village/W11_snowbank_open_half_255.png"),
}

# Clockwise quadrants NW, NE, SE, SW.
const VERTICES = {
	1: ["vertex_outside_corner", 2],
	2: ["vertex_outside_corner", 3],
	3: ["vertex_straight", 2],
	4: ["vertex_outside_corner", 0],
	5: ["vertex_diagonal", 0],
	6: ["vertex_straight", 3],
	7: ["vertex_inside_corner", 3],
	8: ["vertex_outside_corner", 1],
	9: ["vertex_straight", 1],
	10: ["vertex_diagonal", 1],
	11: ["vertex_inside_corner", 2],
	12: ["vertex_straight", 0],
	13: ["vertex_inside_corner", 1],
	14: ["vertex_inside_corner", 0],
}
