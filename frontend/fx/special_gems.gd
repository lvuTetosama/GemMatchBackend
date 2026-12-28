extends RefCounted

# 每颗宝石仍用原来的六色底图。徽记在 40 格的像素网格上画一次，
# 按最近邻放大后与底图合并，交换、拖动和下落可以共用同一张贴图。
static func decorate(original: Image, kind: int, key: String) -> Image:
	var result := original.duplicate() as Image
	result.convert(Image.FORMAT_RGBA8)
	var mark := Image.create(40,40,false,Image.FORMAT_RGBA8)
	match kind:
		1, 2: _arrows(mark,kind==2,key)
		3: _bomb(mark)
		4: _prism(mark)
		_: return result
	mark.resize(result.get_width(),result.get_height(),Image.INTERPOLATE_NEAREST)
	result.blend_rect(mark,Rect2i(Vector2i.ZERO,result.get_size()),Vector2i.ZERO)
	return result

# A 款切面箭头。每种颜色的 0 号是暗边，1 到 6 从背光面过渡到亮点。
const ARROW_COLORS := {
	"ruby":      ["190916","8c0e31","cd2345","ff5367","ff9a98","ffd6c1","fff8e5"],
	"amber":     ["1e0f17","8f3518","c96011","ffac1b","ffdb60","fff1ac","fffceb"],
	"moonstone": ["101022","433b5d","636387","94aed4","c5d7e9","f6f3ef","fffff2"],
	"emerald":   ["07121b","09513f","04905a","2ccd7a","7ee89c","bdf9cb","fffff2"],
	"sapphire":  ["090e1d","152f73","1c5ace","309cf6","64d5fb","b5ebff","fffff4"],
	"amethyst":  ["150d21","602268","9948b3","cd75df","eaa9f1","f9d3f8","fff9e3"],
}

# 左端的像素图，右端水平镜像。纵向火箭交换坐标即可。
const ARROW_TIP := [
	"........0000",
	"......000550",
	".....0056530",
	"....00565430",
	"..0005654200",
	".0056544320.",
	"00565443200.",
	"0655555530..",
	"0544333320..",
	"00433322100.",
	".0043322210.",
	"..0004322100",
	"....00432210",
	".....0043210",
	"......000310",
	"........0000",
]

static func _arrows(mark: Image, vertical: bool, key: String) -> void:
	var colors: Array[Color] = []
	for shade in ARROW_COLORS[key]:
		colors.append(Color(shade))
	var y0 := (mark.get_height() - ARROW_TIP.size()) / 2
	for row in ARROW_TIP.size():
		var line: String = ARROW_TIP[row]
		for col in line.length():
			if line[col] == ".": continue
			var tone := colors[int(line[col])]
			for x in [col, mark.get_width()-1-col]:
				if vertical:
					mark.set_pixel(y0+row, x, tone)
				else:
					mark.set_pixel(x, y0+row, tone)

static func _bomb(mark: Image) -> void:
	# 深色金属球、黄铜引信座和四尖火星。
	var palette := {
		"o":"150f23", "m":"37233b", "s":"343751", "b":"516492", "c":"96bded",
		"w":"fffce5", "h":"ffdf66", "g":"e98e30", "r":"bc481e", "f":"fe6027"
	}
	var rows := [
		"..................f....",
		"...............f..h..f.",
		".................hwh...",
		"...............fhwwwhff",
		"..............ooghwh...",
		".............ohgo.h..f.",
		"..........oooogo..f....",
		".........owhhgoo.......",
		".........ohggrro.......",
		"......ooooorroo........",
		"....ohhccbbsooo........",
		"...ohcbbbbbsmmmo.......",
		"..ohcbccbbssmmmoo......",
		"..ocbwwcbsmmmmooo......",
		".ogbcwwbsmmmmmooho.....",
		".ohbcbbsmmmmmoooho.....",
		".ohbbbssmmmmoooogo.....",
		".ogbssmmmmooooorgo.....",
		".ogssmmmmooooorgro.....",
		"..orsmmoooooorggo......",
		"..ogrmoooooorhgro......",
		"...ogroooorhhgro.......",
		"....orggghgggro........",
		"......orrrroo..........",
		".......ooooo..........."
	]
	for y in rows.size():
		for x in rows[y].length():
			var dot: String = rows[y][x]
			if dot!=".": mark.set_pixel(x+10,y+6,Color(palette[dot]))

static func _prism(mark: Image) -> void:
	# 八个方向各一瓣亮色，沿内外两道切棱改变明度。
	const FACETS := ["ff526b","ff9333","ffe549","4af279","16f6ef","4996ff","934dff","ff4ed3"]
	for y in range(8,32):
		for x in range(8,32):
			var p := Vector2(x-19.5,y-19.5)
			var d := p.abs()
			var radius := maxf(maxf(d.x,d.y),(d.x+d.y)*.71)
			if radius>11.5: continue
			var sector := (p.angle()+PI*.125)*4.0/PI
			var gem := Color(FACETS[posmod(floori(sector),8)])
			var cut := sector-floorf(sector)
			if radius>10.5: gem = Color("1d1136")
			elif radius>9.5: gem = gem.lightened(.56)
			elif radius>7.5: gem = gem.darkened(.38 if cut<.5 else .18)
			elif radius>4.5: gem = gem.lightened(.32 if cut<.5 else .04)
			elif radius>3.0: gem = gem.darkened(.21)
			else: gem = gem.lightened(.78)
			if d.x+d.y<3 or (minf(d.x,d.y)<1 and radius<6): gem = Color.WHITE
			mark.set_pixel(x,y,gem)
	for i in range(-4,5):
		var glow := Color.WHITE if absi(i)<3 else Color("e1fcff")
		mark.set_pixel(13+i,12,glow)
		mark.set_pixel(13,12+i,glow)
