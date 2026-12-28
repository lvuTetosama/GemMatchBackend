extends RefCounted

# 一张贴图正好盖住数字框上方的空位。火舌随时间向上卷，底部和数字框同色。
const W := 64
const H := 32
const RADIUS := [0.0, 15.0, 23.0, 30.0]
const HEIGHT := [0.0, 10.5, 17.5, 23.5]
var pixels := Image.create(W,H,false,Image.FORMAT_RGBA8)
var texture := ImageTexture.create_from_image(pixels)
var noise := FastNoiseLite.new()
var base: Color
var tip: Color
var side: float

func _init(body_color: Color, tip_color: Color, variation: int, position: float) -> void:
	base = body_color
	tip = tip_color
	side = position
	noise.seed = variation
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	noise.frequency = 1.0

# 火势是连续值。升档时只改变宽高，沿用同一片向上移动的纹理。
func paint(canvas: CanvasItem, at: Vector2, level: float, strength: float, drift: float) -> void:
	if level <= 0.0: return
	var low := mini(floori(level),2)
	var blend := level-low
	var width := lerpf(RADIUS[low],RADIUS[low+1],blend)*(.57+.43*strength)
	var height := lerpf(HEIGHT[low],HEIGHT[low+1],blend)*strength
	pixels.fill(Color.TRANSPARENT)
	for y in mini(H-2,ceili(height*1.4)):
		var h := (y+.5)/height
		var tint := base.lerp(tip,smoothstep(.0,1.14,h))
		var bend := y*(.065+.17*sin(drift*1.86-h*4.0)+side*.14)
		var v := y*.074-drift
		for x in range(5,W-5):
			var dx := x-31.5
			var u := dx-bend
			var edge := u/width
			if absf(edge)>1.28: continue
			# 靠乘号的一侧压低焰尖，给上面的计分文字留出空间。
			var limit := smoothstep(11.0,22.0,-side*dx)*smoothstep(3.0,10.0,y)
			var taper := smoothstep(21.0,28.0,absf(dx))*.59
			# 大片起伏决定轮廓，第二层细小涡流让焰尖不时分叉、断开。
			var billow := noise.get_noise_2d(u*.078,v)
			var curl := noise.get_noise_2d(u*.17+billow*.36,v*1.75-drift*.53)
			var heat := .78-.79*edge*edge-h + .50*billow + .16*curl - limit - taper
			if heat > .0:
				pixels.set_pixel(x,H-1-y,tint)
	texture.update(pixels)
	canvas.draw_texture(texture,at-Vector2(0,H))
