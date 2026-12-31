extends RefCounted
## FROM THE GAME. Looks up the start places and attack points of a map. Any code can ask, on any map.
##
## They are Marker3D nodes under the node "Markers" of the map's scene, so they can be seen and moved in the Godot editor. Each stands on the ground
## or the trench floor and belongs to one of the three groups below. An area has the metadata "size" (Vector2, metres along x and z, middle at the
## marker) and "enemy" (Vector2, the way its enemy lies from there, one long). An attack point has neither.

const FRENCH := "french_spawn"        # units of the French can start here, several on one
const BUNKER := "french_bunker"       # the room of a command bunker or shelter: the player and a few men can start inside it. A group of its own, so nobody who asks for FRENCH gets one
const VIET_MINH := "viet_minh_start"  # where an attack forms up
const ATTACK := "attack_point"        # what an attack goes for


## All markers of one group in the scene `map`: [{"name", "at": Vector3, "size": Vector2, "enemy": Vector2}], in the order of the scene.
static func list(map: Node, group: String) -> Array:
	var out: Array = []
	var top := map.get_node_or_null("Markers")
	if top == null:
		return out
	for m in top.get_children():
		if m is Marker3D and m.is_in_group(group):
			out.append({"name": str(m.name), "at": m.position, "size": m.get_meta("size", Vector2.ZERO), "enemy": m.get_meta("enemy", Vector2.ZERO)})
	return out


## The marker of that group nearest the point (x, z), {} when there is none.
static func nearest(map: Node, group: String, q: Vector2) -> Dictionary:
	var best := {}
	for m in list(map, group):
		if best.is_empty() or Vector2(m["at"].x, m["at"].z).distance_squared_to(q) < Vector2(best["at"].x, best["at"].z).distance_squared_to(q):
			best = m
	return best
