extends Node2D
# 显示层只管字体、图标、像素块和屏幕效果，不参与计分。
const SIZE := Vector2(640,432)
const BEND := 0.022
const IVORY := Color("fff4df")
const INK := Color("160f13")
const HONEY := Color("ffbb46")
const SCARLET := Color("ff5247")
const SKY := Color("23b3ff")

var font_cn := FontFile.new()
var font_number := FontFile.new()
var icons := {}
var gems: Array[Texture2D] = []
var glass: ColorRect
var marble: ColorRect
var crt_on := true
var sound_on := true
const NORMAL_RATE := .75
const SPEEDS := [1.0,1.5,2.0]
# 每次打开从 1.5X 开始。局中切换的速度在本次运行内有效，重开一局也保留。
var speed_index := 1
var offset := Vector2.ZERO

func _load_face(face: FontFile, file: String) -> void:
	face.data = FileAccess.get_file_as_bytes("res://fonts/" + file)
	face.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	face.hinting = TextServer.HINTING_NONE
	face.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	face.oversampling = 1.0
	face.allow_system_fallback = false

func _effect(file: String, depth: int) -> ColorRect:
	var area := ColorRect.new()
	area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.size = SIZE
	area.z_index = depth
	var mat := ShaderMaterial.new()
	mat.shader = load("res://fx/" + file + ".gdshader")
	area.material = mat
	add_child(area)
	return area

func _setup_display() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_load_face(font_cn,"fusion-pixel-12px-proportional-zh_hans.otf")
	_load_face(font_number,"m6x11plus.ttf")
	for key in ["device-tv","volume-2","volume-x","trophy","book-open","lightbulb-on","reload","bullseye","wordmark","threshold","win-0","win-1","win-2","win-3"]:
		var svg := FileAccess.get_file_as_string("res://art/icons/" + key + ".svg")
		var image := Image.new()
		if image.load_svg_from_string(svg.replace("currentColor","#ffffff"),2.0) == OK:
			icons[key] = ImageTexture.create_from_image(image)
	marble = _effect("marble",-1)
	glass = _effect("glass",5)
	glass.material.set_shader_parameter("curve", BEND)
	var prefs := ConfigFile.new()
	if prefs.load("res://save/screen.cfg") == OK:
		crt_on = prefs.get_value("screen","crt",true)
		sound_on = prefs.get_value("screen","sound",true)
	_apply_crt()

func _play_rate() -> float:
	# 三档共用一个基准。新 2X 和旧 1.5X 使用同一条时间线。
	return NORMAL_RATE*SPEEDS[speed_index]

func _apply_crt() -> void:
	glass.visible = crt_on

func _save_display() -> void:
	_apply_crt()
	var prefs := ConfigFile.new()
	prefs.set_value("screen","crt",crt_on)
	prefs.set_value("screen","sound",sound_on)
	prefs.save("res://save/screen.cfg")
	queue_redraw()

# Godot 已把窗口位置换算到视口。这里还原 2 倍画布和 CRT 的弯曲。
func _logical(p: Vector2) -> Vector2:
	var pixel := p / 2.0
	if crt_on:
		var unit := 2.0 * pixel / SIZE - Vector2.ONE
		var v := Vector2(unit.y,unit.x)
		pixel = (unit * (Vector2.ONE + BEND * v * v) + Vector2.ONE) * SIZE * 0.5
	return pixel

func _move_origin(at: Vector2) -> void:
	offset = at
	draw_set_transform(offset)

# 用几条不重叠的矩形画台阶圆角。阴影沿下边缘留两三个像素。
func _block(r: Rect2, color: Color, radius := 4) -> void:
	var steps: Array
	match radius:
		0: steps = []
		1: steps = [1]
		2: steps = [2,1]
		3: steps = [3,1,1]
		4: steps = [4,2,1,1]
		5: steps = [5,3,2,1,1]
		_: steps = [6,4,2,2,1,1]
	var h := steps.size()
	for y in h:
		var margin: int = steps[y]
		draw_rect(Rect2(r.position.x+margin,r.position.y+y,r.size.x-2*margin,1),color)
		draw_rect(Rect2(r.position.x+margin,r.end.y-1-y,r.size.x-2*margin,1),color)
	if r.size.y > h*2:
		draw_rect(Rect2(r.position.x,r.position.y+h,r.size.x,r.size.y-2*h),color)

func _slab(r: Rect2, tint: Color, depth := 2, rad := 4) -> void:
	var shadow := r
	shadow.position.y += depth
	_block(shadow, INK, rad)
	_block(r, tint, rad)

func _sink(r: Rect2, tint := Color("1c2429"),rad := 3) -> void:
	_block(r,Color("130f13"),rad)
	r.position.y += 1
	r.size.y -= 1
	_block(r,tint,rad)

func _icon(id: String, center: Vector2, side: int, color: Color, shadow := false) -> void:
	if not icons.has(id): return
	var box := Rect2((center - Vector2.ONE*side*0.5).round(),Vector2.ONE*side)
	if shadow:
		var rear := box
		rear.position.y += 1
		draw_texture_rect(icons[id],rear,false,Color(0,0,0,0.46))
	draw_texture_rect(icons[id],box,false,color)

# 先画右下方的投影，再给字脚补一层短阴影。字形倾斜时光照方向保持不变。
func _digit_shadow(canvas: Node2D, s: String, pen: Vector2, size: int, opacity: float, lift := 0.0, zoom := Vector2.ONE, angle := 0.0) -> void:
	var depth := clampf(size/72.0,.50,1.4)
	var cast := (Vector2(4,6)+Vector2(2,4)*lift)*depth
	var drop := (cast.rotated(-angle)/zoom).round()
	var foot := (Vector2(2,3)*depth).round()
	canvas.draw_string(font_number,pen+drop,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color(.008,.012,.042,.57*opacity))
	canvas.draw_string(font_number,pen+foot,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color(.01,.015,.055,.35*opacity))

# 像素字体按字形网格的整数倍画，再以半像素为单位对齐。
func _type(face: FontFile, s: String, p: Vector2, size: int, tint: Color, shadow: int, bold: int = 0) -> void:
	draw_set_transform(offset,0,Vector2(0.5,0.5))
	var w := face.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	var base := (p*2.0 + Vector2(-(w+bold)*0.5,(face.get_ascent(size)-face.get_descent(size))*0.5)).round()
	if face == font_number and s != "CRT":
		_digit_shadow(self,s,base,size,tint.a)
	elif shadow > 0:
		var dark := Color(0.055,0.026,0.052,0.76*tint.a)
		draw_string(face,base+Vector2(bold,shadow),s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,dark)
	for i in range(bold+1):
		draw_string(face,base+Vector2(i,0),s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,tint)
	draw_set_transform(offset)

func _cn(s: String,x: float,y: float,color:=IVORY,scale:=2,weight:=0) -> void:
	_type(font_cn,s,Vector2(x,y),12*scale,color,2,weight)

func _number(s: String,x: float,y: float,scale: float,color:=IVORY,weight:=0) -> void:
	_type(font_number,s,Vector2(x,y),roundi(18*scale),color,maxi(2,roundi(scale)-2),weight)

# 先放大、轻微回摆，最后精确回到原始字形，避免常驻数字发虚。
func _kick(age: float) -> float:
	if age < 0.0 or age >= 0.25: return 0.0
	var t := age / 0.25
	return sin(t*TAU)*pow(1.0-t,2.0)*1.68

func _pop_number(s: String, p: Vector2, scale: float, color: Color, age: float, power := 1.0, tilt := 1.0, bold := 1) -> void:
	var kick := _kick(age)*power
	if absf(kick)<0.012:
		_number(s,p.x,p.y,scale,color,bold)
		return
	var size := roundi(18*scale)
	var w := font_number.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	var base := Vector2(-(w+bold)*.5,(font_number.get_ascent(size)-font_number.get_descent(size))*.5).round()
	var zoom := Vector2(1.0+.17*kick,1.0+.24*kick)
	draw_set_transform(offset+p-Vector2(0,1.6*kick),tilt*.096*kick,zoom*.5)
	_digit_shadow(self,s,base,size,color.a,maxf(kick,0.0),zoom,tilt*.096*kick)
	for i in range(bold+1):
		draw_string(font_number,base+Vector2(i,0),s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)
	draw_set_transform(offset)

func _glint(point: Vector2, unit: int, color: Color) -> void:
	for i in range(-2,3):
		var w: int = [2,1,0][absi(i)]
		draw_rect(Rect2(point.x-w*unit,point.y+i*unit,(2*w+1)*unit,unit),color)

# 普通棋盘和引力视口使用同一套宝石绘制规则。
func _pose(id: int, at: Vector2, zoom: Vector2, tilt: float, light: float, height := 2.0, shadow_x := 1.0) -> void:
	var rect := Rect2(Vector2(-20,-20),Vector2(40,40))
	draw_set_transform(offset+at+Vector2(shadow_x,height),tilt,zoom)
	var shade := Color(.015,.01,.03,.58).lerp(Color(.022,.012,.03,.57),shadow_x)
	draw_texture_rect(gems[id],rect,false,shade)
	draw_set_transform(offset+at,tilt,zoom)
	draw_texture_rect(gems[id],rect,false,Color(1.0+light,1.0+light,1.0+light))
	draw_set_transform(offset)
