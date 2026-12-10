extends RefCounted

# Horizontal movement against discs. The terrain sampler remains the authority on height.
const WALK_RADIUS := 0.41
const BODY_RADIUS := [0.66, 0.79, 1.00, 0.83, 0.96, 1.02]
const BODY_HALF_LENGTH := [0.73, 0.83, 1.03, 0.94, 0.91, 1.08]
const HEAD_REACH := [1.71,1.89,2.30,2.00,1.86,2.38]
const HEAD_RADIUS := [0.46,0.50,0.66,0.50,0.52,0.62]
const HEAD_HEIGHT := [1.54, 1.89, 2.12, 1.96, 1.62, 2.22]

static func flat(at: Vector3) -> Vector2:
	return Vector2(at.x,at.z)

static func disc(at: Vector3, radius: float) -> Vector3:
	return Vector3(at.x,radius,at.z)

static func body(at: Vector3, angle: float, kind: int) -> Array[Vector3]:
	var forward := Vector3.FORWARD.rotated(Vector3.UP,angle)
	var axis := forward*float(BODY_HALF_LENGTH[kind])*0.73
	var radius: float = BODY_RADIUS[kind]
	return [disc(at+axis,radius),disc(at-axis,radius),disc(at+forward*float(HEAD_REACH[kind]),HEAD_RADIUS[kind])]

static func move(from: Vector3, wanted: Vector3, radius: float, blockers: Array[Vector3]) -> Vector3:
	var start := flat(from)
	var rest := flat(wanted)-start
	for pass_index in range(4):
		var earliest := 1.0
		var contact := Vector2.ZERO
		for obstacle in blockers:
			var reach := radius+obstacle.y
			var gap := start-flat(obstacle)
			if gap.length_squared() > pow(reach+rest.length()+0.02,2):
				continue
			if gap.length_squared() < reach*reach:
				# Slide out of an initial overlap without making an inward step.
				var away := gap.normalized() if gap.length_squared() > 0.000001 else Vector2.RIGHT
				if rest.dot(away) < 0.0:
					earliest = 0.0
					contact = away
				continue
			var a := rest.length_squared()
			var b := gap.dot(rest)
			var c := gap.length_squared()-reach*reach
			var discriminant := b*b-a*c
			if a < 0.0000001 or b >= 0.0 or discriminant < 0.0:
				continue
			var fraction := (-b-sqrt(discriminant))/a
			if fraction >= 0.0 and fraction < earliest:
				earliest = fraction
				contact = (gap+rest*fraction).normalized()
		if earliest == 1.0:
			start += rest
			break
		var applied := maxf(0.0,earliest-0.001)
		start += rest*applied
		rest = (rest*(1.0-applied)).slide(contact)
		if rest.length_squared() < 0.0000001:
			break
	return Vector3(start.x,wanted.y,start.y)

static func lane_clear(from: Vector3, to: Vector3, radius: float, blockers: Array[Vector3]) -> bool:
	return flat(move(from,to,radius,blockers)-to).length() < 0.12

static func clear(at: Vector3, radius: float, blockers: Array[Vector3]) -> bool:
	for blocker in blockers:
		if flat(at-blocker).length_squared() < pow(radius+blocker.y,2):
			return false
	return true

static func blade_contact(base: Vector3, tip: Vector3, center: Vector3, top: float, radius: float) -> Vector3:
	var points := Geometry3D.get_closest_points_between_segments(base,tip,center+Vector3.UP*0.48,center+Vector3.UP*top)
	return points[0] if points[0].distance_squared_to(points[1]) <= radius*radius else Vector3.INF

static func lane_contact(at: Vector3, from: Vector3, to: Vector3, width: float, radius: float) -> bool:
	var axis := flat(to-from)
	var offset := flat(at-from)
	var progress := offset.dot(axis)/maxf(0.001,axis.length_squared())
	if progress < -radius/maxf(0.01,axis.length()) or progress > 1.0+radius/maxf(0.01,axis.length()):
		return false
	return (offset-axis*clampf(progress,0.0,1.0)).length_squared() <= pow(width+radius,2)

static func separation(at: Vector3, angle: float, kind: int, obstacles: Array[Vector3]) -> Vector2:
	var push := Vector2.ZERO
	for sample in body(at,angle,kind):
		var center := flat(sample)
		for obstacle in obstacles:
			var reach := float(sample.y)+float(obstacle.y)
			var away := center-flat(obstacle)
			var dist_sq := away.length_squared()
			if dist_sq < reach*reach:
				var dir := away.normalized() if dist_sq > 0.000001 else Vector2.RIGHT
				push += dir*(reach-sqrt(dist_sq))
	return push
