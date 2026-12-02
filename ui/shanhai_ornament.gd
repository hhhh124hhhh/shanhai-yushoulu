extends Control

const Palette = preload("res://ui/shanhai_skin.gd")
var landmark := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var gold := Color(Palette.GOLD,0.64)
	if landmark:
		var center := size.x*0.5
		var y := size.y*0.5
		for side in [-1.0,1.0]:
			var base := Vector2(center+side*70,y)
			draw_line(base,base+Vector2(side*65,0),gold,1.0,true)
			var points := PackedVector2Array([base,base+Vector2(side*15,0),base+Vector2(side*26,-7),base+Vector2(side*36,-1),base+Vector2(side*47,-4),base+Vector2(side*55,0)])
			draw_polyline(points,gold,1.0,true)
		var tip := Vector2(center,size.y-2)
		draw_polyline(PackedVector2Array([tip+Vector2(-15,0),tip+Vector2(-4,0),tip+Vector2(0,-4),tip+Vector2(4,0),tip+Vector2(0,4),tip+Vector2(-4,0)]),gold,1.0,true)
		draw_line(tip+Vector2(4,0),tip+Vector2(15,0),gold,1.0,true)
		return
	for level in 3:
		var points := PackedVector2Array()
		var start := size-Vector2(86,3+level*4)
		for sample in 22:
			var x := float(sample)*3.7
			var y := -pow(x/83.0,2)*13.0+sin(x*0.11+level*0.48)*2.9
			points.append(start+Vector2(x,y))
		draw_polyline(points,Color(Palette.GOLD,0.26),1.0,true)
