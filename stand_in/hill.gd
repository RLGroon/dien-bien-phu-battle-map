extends RefCounted
## MADE FOR THIS EXCERPT. Reads the hill from data/hill.json and data/heights.bin, which were written out of the full game. There the same things come
## from the code that builds the 3D trenches.

const FILE := "res://data/hill.json"
const HEIGHTS := "res://data/heights.bin"


class Ground extends RefCounted:
	var N := 0
	var X0 := 0.0
	var Z0 := 0.0
	var orig := PackedFloat32Array()

	func at(x: float, z: float) -> float:
		return orig[clampi(roundi(z - Z0), 0, N - 1) * N + clampi(roundi(x - X0), 0, N - 1)]


class Piece extends RefCounted:
	var name := ""
	var kind := ""                     # "fire" or "comm" (trenches), "ring" (gun nest, mortar pit, round junction), "room" (shelter)
	var pts := PackedVector2Array()
	var c := PackedVector2Array()      # the middle line of a trench
	var w := 0.0                       # half the width, or the radius
	var size := Vector2.ZERO


## Every stretch of trench, and who holds it as far as the French know.
class Trenches extends RefCounted:
	const KEEP_S := 20.0               # a stretch stays "held by us" this long after the last man has left it (a guess)
	var stretches: Array = []
	var held_until := {}
	var now := 0.0

	func stretch_at(q: Vector2, extra := 0.0) -> int:
		var best := INF
		var id := -1
		for s: Dictionary in stretches:
			var reach: float = float(s["half"]) + extra
			if not (s["box"] as Rect2).grow(reach).has_point(q):
				continue
			var line: PackedVector2Array = s["line"]
			var d := line[0].distance_to(q)
			for i in line.size() - 1:
				d = minf(d, Geometry2D.get_closest_point_to_segment(q, line[i], line[i + 1]).distance_to(q))
			if d <= reach and d < best:
				best = d
				id = s["id"]
		return id

	func holder(id: int, _side: String) -> String:
		return "friendly" if float(held_until.get(id, -1.0)) > now else "empty"


## The wire and the two buildings that the map names.
class Works extends Node:
	var buildings: Array = []
	var wire: Array = []


## The node "Markers" of the map, and its works under the name the map asks for.
class Scene extends Node3D:
	var structures: Node


var ground := Ground.new()
var trenches := Trenches.new()
var pieces: Array = []
var craters: Array = []
var scene := Scene.new()


static func v(a: Array) -> Vector2:
	return Vector2(a[0], a[1])


static func line(a: Array) -> PackedVector2Array:
	return PackedVector2Array(a.map(func(q: Array) -> Vector2: return v(q)))


func load_file() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	ground.N = int(d["n"])
	ground.X0 = float(d["x0"])
	ground.Z0 = float(d["z0"])
	var raw := FileAccess.get_file_as_bytes(HEIGHTS)
	ground.orig.resize(ground.N * ground.N)
	for i in ground.orig.size():
		ground.orig[i] = raw.decode_u16(i * 2) / 1000.0
	for e: Dictionary in d["pieces"]:
		var p := Piece.new()
		p.name = e["name"]
		p.kind = e["kind"]
		p.pts = line(e["at"])
		p.c = line(e["line"])
		p.w = float(e["w"])
		p.size = v(e["size"])
		pieces.append(p)
	for e: Dictionary in d["stretches"]:
		var l := line(e["line"])
		var box := Rect2(l[0], Vector2.ZERO)
		for q in l:
			box = box.expand(q)
		trenches.stretches.append({"id": int(e["id"]), "type": e["type"], "metres": float(e["metres"]), "half": float(e["half"]), "line": l, "box": box,
			"neighbours": (e["neighbours"] as Array).map(func(n: float) -> int: return int(n))})
	craters = d["craters"]
	var top := Node3D.new()
	top.name = "Markers"
	scene.add_child(top)
	for e: Dictionary in d["markers"]:
		var m := Marker3D.new()
		m.name = e["name"]
		m.add_to_group(e["group"])
		var q := v(e["at"])
		m.position = Vector3(q.x, ground.at(q.x, q.y), q.y)
		m.set_meta("size", v(e["size"]))
		m.set_meta("enemy", v(e["enemy"]))
		top.add_child(m)
	var works := Works.new()
	for e: Dictionary in d["buildings"]:
		var p := Piece.new()
		p.pts = PackedVector2Array([v(e["at"])])
		works.buildings.append({"kind": e["kind"], "piece": p})
	for e: Array in d["wire"]:
		works.wire.append([v(e[0]), v(e[1])])
	scene.structures = works
	scene.add_child(works)
