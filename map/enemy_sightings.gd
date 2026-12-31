extends Node
## FROM THE GAME. Which enemies the player's side sees, and where it last saw the others. For the tactical map only: no soldier asks it, and it
## changes nothing about them.
##
## An enemy is SEEN when a man of the side has a clear line to him: the soldier code's own line of sight (fight _sees), or a man who is choosing whom to
## fire at has just seen him ("seen_t"). Every enemy is looked at LOOK_S apart: first by the man who saw him last, then by the NEAREST nearest men and by OTHERS
## more in turn, so that a man far off with a good view counts too. The map never gets the true place of an enemy, only the place where he was at the last look.
## Not seen for SEEN_S: his marker turns gray, stays where he was last seen and fades out over FADE_S. An enemy who falls in sight is taken off at once;
## one who falls out of sight keeps his gray marker, because the side does not know.
## All numbers are guesses, named here so they can be tuned.
##
## groups() is what the map draws: enemies of one KIND near each other are one marker with the word for their
## kind and how long ago they were seen. The word is the same for one man and for thirty: the map never says how many. The kind is told by the gun he
## carries, or by what he does (sappers). So far there are only rifles, submachine guns and light machine guns; the other kinds wait for their soldiers.

const LOOK_S := 0.25
const NEAREST := 6
const OTHERS := 6
const SEEN_S := 1.0            # (three looks and more: a man who runs past a post does not flicker)
const FADE_S := 20.0           # as long as the soldiers remember who holds a trench (hill_orders.gd HOLD_KEEP_S), so marker and trench go together

const KIND_OF := {"mauser": "rifles", "mas36": "rifles", "garand": "rifles", "carbine": "rifles", "type50": "submachine guns", "mat49": "submachine guns", "thompson": "submachine guns", "sten": "submachine guns",
	"zb26": "machine gun", "fm2429": "machine gun", "m1919": "machine gun", "recoilless": "recoilless gun", "mortar": "mortar"}
const SAPPER_STATES := ["cut", "sap", "sapper"]

var fight: Node
var side := "fr"
var _marks := {}               # the man's node id -> {"man", "at", "t": last seen, "by": who saw him, {} = seen while choosing whom to fire at, "gone": he fell out of sight}
var _todo: Array = []
var _todo_n := 1
var _turn := 0
var _t_was := 0.0
var ms_sum := 0.0             # what the looking took in all, and the worst frame (readings)
var ms_worst := 0.0


func setup(the_fight: Node) -> void:
	fight = the_fight


## What the map may draw: [{"at": Vector3, "seen": true (now) or false, "left": 1 (just lost) to 0 (gone), "age": seconds since he was seen, "kind"}].
func list() -> Array:
	var out: Array = []
	for id: int in _marks:
		var age: float = fight._t - float(_marks[id]["t"])
		out.append({"at": _marks[id]["at"], "seen": age <= SEEN_S, "left": clampf(1.0 - (age - SEEN_S) / FADE_S, 0.0, 1.0), "id": id, "age": age, "kind": _marks[id]["kind"]})
	return out


static func kind_of(m: Dictionary) -> String:
	return "sappers" if m.get("state", "") in SAPPER_STATES else KIND_OF.get(str(m.get("gun", "")), "enemy")


## The markers of list() as the map draws them: men of one kind within `reach` metres of the first of them are one marker, red as long as one of them is seen:
## [{"at": the middle of those who are seen, or of all when none is, "kind", "seen", "age": of the one seen last, "left"}]. Nothing in it says how many they are.
func groups(reach: float) -> Array:
	var out: Array = []
	var all := list()
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["id"] < b["id"])   # (always the same first man, so the markers do not jump)
	for e: Dictionary in all:
		var near := out.filter(func(o: Array) -> bool: return o[0]["kind"] == e["kind"] and Vector2(o[0]["at"].x - e["at"].x, o[0]["at"].z - e["at"].z).length() <= reach)
		if near.is_empty():
			out.append([e])
		else:
			near[0].append(e)
	return out.map(func(o: Array) -> Dictionary:
		var now := o.filter(func(e: Dictionary) -> bool: return e["seen"])
		var from := o if now.is_empty() else now
		return {"kind": o[0]["kind"], "seen": not now.is_empty(), "at": from.reduce(func(a: Vector3, e: Dictionary) -> Vector3: return a + e["at"], Vector3.ZERO) / from.size(),
			"age": from.map(func(e: Dictionary) -> float: return e["age"]).min(), "left": from.map(func(e: Dictionary) -> float: return e["left"]).max()})


func _physics_process(_delta: float) -> void:
	if fight == null or not is_instance_valid(fight):
		return
	var t0 := Time.get_ticks_usec()
	_tick()
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	ms_sum += ms
	ms_worst = maxf(ms_worst, ms)


func _tick() -> void:
	var t: float = fight._t
	if t < _t_was:   # (a new fight)
		_marks.clear()
		_todo.clear()
	_t_was = t
	for id: int in _marks.keys():
		var e: Dictionary = _marks[id]
		var age := t - float(e["t"])
		if age > SEEN_S + FADE_S:
			_marks.erase(id)
		elif not e["gone"] and not _up(e["man"]):
			if age <= SEEN_S:
				_marks.erase(id)
			else:
				e["gone"] = true
	if _todo.is_empty():
		_todo = (fight.men as Array).filter(func(m: Dictionary) -> bool: return m["side"] != side and _up(m))
		_todo_n = maxi(1, ceili(_todo.size() / (LOOK_S * Engine.physics_ticks_per_second)))
		_turn += OTHERS
		if _todo.is_empty():
			return
	var own: Array = (fight.men as Array).filter(func(m: Dictionary) -> bool: return m["side"] == side and _up(m))
	for k in mini(_todo_n, _todo.size()):
		var m: Dictionary = _todo.pop_back()
		if _up(m):
			_look(m, own, t)


func _up(m: Dictionary) -> bool:
	return m.has("node") and is_instance_valid(m["node"]) and fight._active(m)


func _look(e: Dictionary, own: Array, t: float) -> void:
	var p := (e["node"] as Node3D).global_position
	if side == "fr" and t - float(e.get("seen_t", -INF)) <= LOOK_S:
		_mark(e, e["seen_p"], float(e["seen_t"]), {})
		return
	var by: Dictionary = _marks.get((e["node"] as Node3D).get_instance_id(), {}).get("by", {})
	if not by.is_empty() and _up(by) and fight._sees(by, e):
		_mark(e, p, t, by)
		return
	var rows: Array = []
	for k in own.size():
		rows.append([(own[k]["node"] as Node3D).global_position.distance_squared_to(p), k])
	rows.sort()
	for k in mini(rows.size(), NEAREST + OTHERS):
		var j := k if k < NEAREST or rows.size() <= NEAREST + OTHERS else NEAREST + (_turn + k) % (rows.size() - NEAREST)
		if fight._sees(own[rows[j][1]], e):
			_mark(e, p, t, own[rows[j][1]])
			return


func _mark(e: Dictionary, at: Vector3, t: float, by: Dictionary) -> void:
	var id: int = (e["node"] as Node3D).get_instance_id()
	if not _marks.has(id) or t >= float(_marks[id]["t"]):
		_marks[id] = {"man": e, "at": at, "t": t, "by": by, "gone": false, "kind": kind_of(e)}
