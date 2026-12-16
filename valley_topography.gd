extends RefCounted

const Capabilities = preload("res://beast_capabilities.gd")
const JIANHU := Vector3(-25,0,-180)
const JIANHU_RADIUS := 15.0
const JIANHU_THICKNESS := 0.05
const JIANHU_SURFACE_OFFSET := 0.06+JIANHU_THICKNESS*0.5
# The geometric center is inside shrine #5's collision disc.
const RESONANCE := Vector3(-30,0,-184)
const WADE_LIMIT := 0.42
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

static func in_crosswind(at: Vector3) -> bool:
	return at.x > 23.0 and at.x < 36.0 and at.z < -59.0 and at.z > -79.0

static func travel_speed(at: Vector3, heading: Vector3, mounted_kind: int, terrain: GDScript) -> float:
	if heading.length_squared() < 0.05 or at.z < -76.0:
		return 1.0
	var lead := at+heading*1.35
	var grade: float = (terrain.elevation(lead.x,lead.z)-terrain.elevation(at.x,at.z))/1.35
	var wind_rider := Capabilities.can_traverse(mounted_kind,&"headwind_slope",true)
	# The wind rider already ignores the lateral drift in World. Also waive
	# the ordinary uphill loss here, without changing grades in other regions.
	if wind_rider and in_crosswind(at) and grade > 0.0:
		return 1.0
	var climb_loss := 0.34 if wind_rider else (0.45 if mounted_kind == 2 else 0.58)
	return 1.0-climb_loss*smoothstep(0.13,0.92,grade)+(0.12 if mounted_kind >= 0 else 0.06)*smoothstep(0.12,0.68,-grade)

static func jianhu_surface(terrain: GDScript) -> float:
	return terrain.jianhu_surface_y

# The old cylinder ended in mid-air over the south slope. Raise only the
# crossing's submerged bed and ease it back into the hillside on the far bank.
# Same sampler drives the terrain mesh, actor feet, water and dismount checks.
static func jianhu_shoal(x: float, z: float, base: float, surface: float) -> float:
	var radius := Vector2(x-JIANHU.x,z-JIANHU.z).length()
	var blend := smoothstep(-181.0,-185.0,z)*smoothstep(-38.0,-33.0,x)*smoothstep(-21.0,-25.0,x)
	blend *= smoothstep(24.0,18.0,radius)
	var bed := surface-0.76+0.91*smoothstep(9.8,14.7,radius)
	return lerpf(base,maxf(base,bed),blend)

static func jianhu_depth(at: Vector3, terrain: GDScript) -> float:
	if Vector2(at.x-JIANHU.x,at.z-JIANHU.z).length_squared() >= JIANHU_RADIUS*JIANHU_RADIUS:
		return 0.0
	return maxf(0.0,jianhu_surface(terrain)-terrain.elevation(at.x,at.z))

# Both shores use the same threshold. The pass applies only to southern water,
# never to the old roadside tarn. Ignore input Y (e.g. the seated rider).
static func depth(at: Vector3, terrain: GDScript, mounted_kind := -1) -> float:
	if at.z < JIANHU.z+JIANHU_RADIUS:
		return 0.0 if Capabilities.can_traverse(mounted_kind,&"jianhu_water",true) else jianhu_depth(at,terrain)
	var relative := (Vector2(at.x,at.z)-TARN)/Vector2(10.6,8.05)
	if relative.length_squared() >= 1.0:
		return 0.0
	return WATERLINE-terrain.elevation(at.x,at.z)

static func can_stand(at: Vector3, terrain: GDScript) -> bool:
	return depth(at,terrain) <= WADE_LIMIT

static func dry_approach(from: Vector3, to: Vector3, terrain: GDScript) -> bool:
	var steps := maxi(1,ceili(from.distance_to(to)/0.4))
	for i in range(1,steps+1):
		if not can_stand(from.lerp(to,float(i)/steps),terrain):
			return false
	return true

static func keep_to_bank(from: Vector3, next: Vector3, terrain: GDScript, mounted_kind := -1) -> Vector3:
	var after := depth(next,terrain,mounted_kind)
	if after <= WADE_LIMIT or after < depth(from,terrain,mounted_kind):
		return next
	var along_x := Vector3(next.x,from.y,from.z)
	var along_z := Vector3(from.x,from.y,next.z)
	if depth(along_x,terrain,mounted_kind) <= WADE_LIMIT:
		return along_x
	if depth(along_z,terrain,mounted_kind) <= WADE_LIMIT:
		return along_z
	return from
