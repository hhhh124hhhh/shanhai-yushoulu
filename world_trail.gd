extends Control

const Land = preload("res://landscape.gd")
var points: Array = []
var discoveries: Dictionary = {}
var font: Font
var now := Vector2.ZERO

func projected(at: Vector2) -> Vector2:
	return Vector2(12.0+inverse_lerp(-58,58,at.x)*(size.x-24.0),12.0+inverse_lerp(-243,43,at.y)*(size.y-24.0))

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#1b3333"))
	draw_rect(Rect2(Vector2.ZERO,size),Color("#567672"),false,1.0)
	for x in [-40,0,40]:
		draw_line(projected(Vector2(x,-243)),projected(Vector2(x,43)),Color("#284747"),1.0)
	for z in [-210,-150,-90,-30,30]:
		draw_line(projected(Vector2(-58,z)),projected(Vector2(58,z)),Color("#284747"),1.0)
	var previous := Vector2.INF
	for point in points:
		var position := Vector2(float(point[0]),float(point[1]))
		if previous != Vector2.INF and previous.distance_to(position) <= 18:
			draw_line(projected(previous),projected(position),Color("#b6d7bf"),2.0,true)
		if point.size() == 4:
			draw_circle(projected(position),4.0,Color("#f0ba78"))
		previous = position
	for place in discoveries:
		var point: Array = discoveries[place]
		var at := projected(Vector2(float(point[0]),float(point[1])))
		draw_circle(at,3.4,Color("#82c7b6"))
		draw_string(font,Vector2(8,clampf(at.y-4,12,size.y-5)),place,HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("#a8d3c2"))
	draw_circle(projected(now),5.1,Color("#f4d39e"))
	draw_string(font,Vector2(size.x-24,17),"北",HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("#f4d39e"))
