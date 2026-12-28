extends "res://display.gd"

# 只有全消时才绘制这层。视口包含实时棋盘、宝石、残影和边框，
# 之后再画吸积盘和文字，最后由主画布统一处理 CRT。
const WIDTH := 780
var table
var BOARD: Rect2
var screen := SubViewport.new()
var plane := Sprite2D.new()
var lens := ShaderMaterial.new()
var clock := -1.0

func attach(game) -> void:
	table = game
	BOARD = game.BOARD
	gems = game.gems
	game.marble.z_index = -2
	screen.size = Vector2i(WIDTH, WIDTH)
	screen.transparent_bg = true
	screen.disable_3d = true
	screen.gui_disable_input = true
	screen.handle_input_locally = false
	screen.render_target_update_mode = SubViewport.UPDATE_DISABLED
	game.add_child(screen)
	screen.add_child(self)
	scale = Vector2(2,2)
	position = Vector2.ONE * (WIDTH / 2.0) - 2.0 * BOARD.get_center()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lens.shader = preload("res://fx/gravity.gdshader")
	plane.material = lens
	plane.texture = screen.get_texture()
	plane.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	plane.scale = Vector2(.5,.5)
	plane.position = game.BOARD_OFFSET + BOARD.get_center()
	plane.z_index = -1
	plane.visible = false
	game.add_child(plane)

func set_clock(t: float) -> void:
	if t < 0.0 and clock < 0.0: return
	clock = t
	plane.visible = t >= 0.0
	if not plane.visible:
		screen.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	lens.set_shader_parameter("elapsed", t)
	lens.set_shader_parameter("horizon", table.gold_eclipse.core_radius(t))
	queue_redraw()

func _draw() -> void:
	if clock < 0.0: return
	table._grid(self)
	table.gold_eclipse.draw_field(self,table.board,clock)

func _center(i: int) -> Vector2:
	return table._center(i)
