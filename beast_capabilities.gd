extends RefCounted

# Save v1 stores Beast.kind as the key. Never renumber; a missing species
# gets no permissions. These constants are shared, recursively read-only.
const BY_KIND := {
	0: {"terrain_tags": [&"ember_path"], "explore_action_id": &"ember_path", "requires_mount": true, "explore_cd": 2.0},
	1: {"terrain_tags": [&"headwind_slope"], "explore_action_id": &"ride_wind", "requires_mount": true, "explore_cd": 2.0},
	2: {"terrain_tags": [], "explore_action_id": &"break_stone", "requires_mount": true, "explore_cd": 2.0},
	3: {"terrain_tags": [], "explore_action_id": &"break_thorn", "requires_mount": false, "explore_cd": 3.6},
	4: {"terrain_tags": [&"jianhu_water"], "explore_action_id": &"lake_resonance", "requires_mount": false, "explore_cd": 5.0},
	5: {"terrain_tags": [], "explore_action_id": &"trace_reveal", "requires_mount": false, "explore_cd": 8.0},
}
const NONE := {"terrain_tags": [], "explore_action_id": &"", "requires_mount": false, "explore_cd": 0.0}

static func ability(kind: int) -> Dictionary:
	return BY_KIND.get(kind,NONE)

static func can_traverse(kind: int, tag: StringName, mounted: bool) -> bool:
	return mounted and ability(kind).terrain_tags.has(tag)
