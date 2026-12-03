extends RefCounted

const FOX_LANE := Vector2(-20.0,-31.0)
const TARN := Vector2(10.0,-33.0)
const WATERLINE := -0.22

static func swell(x: float, z: float, center: Vector2, radius: Vector2) -> float:
	var p := (Vector2(x,z)-center)/radius
	return exp(-p.length_squared())

static func relief(x: float, z: float) -> float:
	var limit := smoothstep(-81.0,-74.0,z)*smoothstep(39.0,29.0,z)
	var shoulders := 5.8*swell(x,z,Vector2(-13,8),Vector2(7,15))
	shoulders += 8.1*swell(x,z,Vector2(11,5),Vector2(8,16))
	var camp_grade := swell(x,z,Vector2(0,19),Vector2(9.0,8.1))
	shoulders *= 1.0-0.56*camp_grade
	var basin := -1.25*swell(x,z,Vector2(-2,2),Vector2(6,9))
	var lip := 3.2*swell(x,z,Vector2(-7,-20),Vector2(13,9))
	var cut := (1.0-swell(x,z,FOX_LANE,Vector2(2.25,11)))
	var banks := 5.9*swell(x,z,Vector2(-21,-31),Vector2(18,5.9))*cut
	var hollow := -4.15*swell(x,z,TARN,Vector2(9,7))
	var shelf := 3.65*swell(x,z,Vector2(27,-55),Vector2(14,12))
	var ridge := 5.6*swell(x,z,Vector2(31,-67),Vector2(12,14))
	var lee := -1.25*swell(x,z,Vector2(10,-69),Vector2(6,12))
	var western := 4.5*swell(x,z,Vector2(-34,-44),Vector2(9,14))
	return (shoulders+basin+lip+banks+hollow+shelf+ridge+lee+western)*limit

static func travel_speed(at: Vector3, heading: Vector3, mounted_kind: int, terrain: GDScript) -> float:
	if heading.length_squared() < 0.05 or at.z < -76.0:
		return 1.0
	var lead := at+heading*1.35
	var grade: float = (terrain.elevation(lead.x,lead.z)-terrain.elevation(at.x,at.z))/1.35
	var climb_loss := 0.34 if mounted_kind == 1 else (0.45 if mounted_kind == 2 else 0.58)
	return 1.0-climb_loss*smoothstep(0.13,0.92,grade)+(0.12 if mounted_kind >= 0 else 0.06)*smoothstep(0.12,0.68,-grade)

static func depth(at: Vector3, terrain: GDScript) -> float:
	var relative := (Vector2(at.x,at.z)-TARN)/Vector2(10.6,8.05)
	if relative.length_squared() >= 1.0:
		return 0.0
	return WATERLINE-terrain.elevation(at.x,at.z)

static func keep_to_bank(from: Vector3, next: Vector3, terrain: GDScript) -> Vector3:
	var after := depth(next,terrain)
	if after <= 0.42 or after < depth(from,terrain):
		return next
	var along_x := Vector3(next.x,from.y,from.z)
	var along_z := Vector3(from.x,from.y,next.z)
	if depth(along_x,terrain) <= 0.42:
		return along_x
	if depth(along_z,terrain) <= 0.42:
		return along_z
	return from
