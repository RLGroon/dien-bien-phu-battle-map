extends Node
## Checks what the excerpt claims. Run it from the project folder; it takes under a minute and needs no window:
##   godot --headless --fixed-fps 60 res://tests/check.tscn
## The last line says how many checks passed.

const Main := preload("res://main.tscn")
const Rules := preload("res://map/skirmish_rules.gd")

var _n := 0
var _bad := 0
var s: Node                    # the running excerpt
var map: CanvasLayer


func _ready() -> void:
	get_window().size = Vector2i(1600, 900)
	_rules()
	await _orders()
	await _markers()
	await _whole_fight()
	await _lost()
	print("RESULT: %d of %d checks passed" % [_n - _bad, _n])
	get_tree().quit(1 if _bad > 0 else 0)


func _say(what: String, ok: bool, more := "") -> void:
	_n += 1
	_bad += int(not ok)
	print("%s  %s%s" % ["pass" if ok else "FAIL", what, "" if more == "" else "  (%s)" % more])


func _start(number: int) -> void:
	if s != null:
		s.queue_free()
		await get_tree().process_frame
	s = Main.instantiate()
	s.start_number = number
	add_child(s)
	map = s.tactical
	await _wait(0.5)


## The map is put out of sight while time passes, so that it is not drawn thousands of times for nobody.
func _wait(seconds: float) -> void:
	map.is_open = false
	for i in int(seconds * 60.0):
		await get_tree().physics_frame
	map.is_open = true


# ------------------------------------------------------------------ the rules, with made-up numbers

func _new(change := {}) -> RefCounted:
	var set_up: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/skirmish.json"))
	for part: String in change:
		(set_up[part] as Dictionary).merge(change[part], true)
	var r := Rules.new()
	r.setup(set_up)
	return r


func _go(r: RefCounted, seconds: float, dead_fr: int, dead_vm: int, on_fr: int, on_vm: int) -> void:
	for i in int(round(seconds / 0.25)):
		r.tick(0.25, {"fr": dead_fr, "vm": dead_vm}, {"fr": on_fr, "vm": on_vm})


func _rules() -> void:
	var r := _new()
	_go(r, 1.0, 5, 40, 0, 0)
	_say("rules: each man killed costs one ticket", r.tickets("fr") == 115 and r.tickets("vm") == 260)
	r = _new()
	_go(r, 119.5, 0, 0, 0, 3)
	var early: String = r.winner
	_go(r, 0.5, 0, 0, 0, 3)
	_say("rules: the summit is won at 2:00 and not before", early == "" and r.winner == "vm" and r.reason == "summit")
	r = _new()
	_go(r, 100.0, 0, 0, 0, 3)
	_go(r, 30.0, 0, 0, 1, 3)
	var stood: float = r.hold
	_go(r, 1.0, 0, 0, 1, 0)
	_say("rules: with both sides on the summit the count stands still, and it starts over once the attackers are pushed off", is_equal_approx(stood, 100.0) and r.hold == 0.0)
	r = _new({"defender": {"tickets": 30}})
	_go(r, 1.0, 29, 0, 0, 0)
	early = r.winner
	_go(r, 0.25, 30, 0, 0, 0)
	_say("rules: the side whose last ticket is gone has lost", early == "" and r.winner == "vm" and r.reason == "tickets")
	r = _new({"points": {"start": 100}})
	var poor: bool = r.pay("fr", 130)
	_go(r, 30.0, 0, 0, 0, 0)
	_say("rules: 130 points cannot be paid with 100, and can 30 seconds later", not poor and r.pay("fr", 130) and is_equal_approx(r.points["fr"], 0.0))


# ------------------------------------------------------------------ orders, as real mouse clicks on the map

func _click(at: Vector2, button := MOUSE_BUTTON_LEFT, shift := false, alt := false) -> void:
	for down: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = button
		ev.pressed = down
		ev.position = at + Vector2(0, map.map_top())
		ev.global_position = ev.position
		ev.shift_pressed = shift
		ev.alt_pressed = alt
		get_viewport().push_input(ev, true)
	await get_tree().process_frame


func _middle(u: Dictionary) -> Vector2:
	var ms: Array = map.men_up(u)
	return ms.reduce(func(a: Vector2, m: Dictionary) -> Vector2: return a + Vector2(m["node"].position.x, m["node"].position.z), Vector2.ZERO) / ms.size()


func _orders() -> void:
	await _start(11)
	await _wait(1.0)
	var u: Dictionary = map.my_units()[0]
	await _click(map.boxes()[0]["box"].get_center())
	_say("orders: a click on a unit's box picks it", is_same(map.unit_picked(), u))
	await _click(map.to_screen(Vector2(-70, 10)), MOUSE_BUTTON_RIGHT)
	await _click(map.to_screen(Vector2(-55, -10)), MOUSE_BUTTON_RIGHT, true)
	_say("orders: right click and Shift + right click give a way of two points", map.paths.points_left(u).size() == 2)
	await _wait(75.0)
	var off := _middle(u).distance_to(Vector2(-55, -10))
	_say("orders: the unit went by the first point to the second", map.paths.points_left(u).size() == 1 and off < 12.0, "its middle is %.0f m from the point" % off)
	await _click(map.to_screen(Vector2(-60, 20)), MOUSE_BUTTON_RIGHT, false, true)
	_say("orders: Alt + right click means stay exactly there", u["order"] == "exact")
	var purse: float = s.skirmish.rules.points["fr"]
	var n: int = map.call_in("legion")
	_say("calling: 30 Legion men come for 120 points", n == 30 and is_equal_approx(s.skirmish.rules.points["fr"], purse - 120.0))
	_say("calling: the next unit is refused, there are too few points", map.call_in("paras") == 0 and "too few points" in map.said)


# ------------------------------------------------------------------ what the map may and may not show

func _markers() -> void:
	await _start(12)
	var f: Node = s.fight
	for m: Dictionary in f.men:
		m["up"] = m["side"] == "fr" and not m.has("way_off") and m == f.men[0]     # (one Frenchman, alone on the hill, in the open)
		m["fire_at"] = INF
	var me: Dictionary = f.men[0]
	me["trench"] = false
	f._put(me, Vector2(100, 70))
	var foe: Dictionary = f._man("vm", "mauser", Vector2(120, 70))
	foe["fire_at"] = INF
	f.goal = Vector2(120, 70)
	var hidden := Vector2(-100, -100)
	f._put(foe, hidden)
	_say("markers: test set-up, the far place is out of sight and the near one in sight", not f._sees(me, foe))
	await _wait(1.0)
	_say("markers: an enemy nobody has seen is not on the map", map.sightings.list().is_empty())
	f._put(foe, Vector2(120, 70))
	await _wait(1.0)
	var l: Array = map.sightings.groups(15.0)
	_say("markers: in sight he is red and named by kind", l.size() == 1 and l[0]["seen"] and l[0]["kind"] == "rifles")
	f._put(foe, hidden)
	f.goal = hidden
	foe["way"] = PackedVector2Array()
	await _wait(8.0)
	l = map.sightings.groups(15.0)
	_say("markers: out of sight he is gray, stays where he was last seen, and says how long ago", l.size() == 1 and not l[0]["seen"] and Vector2(l[0]["at"].x, l[0]["at"].z).distance_to(Vector2(120, 70)) < 3.0 and l[0]["age"] > 6.0, "seen %.0f s ago" % l[0]["age"] if l.size() == 1 else "")
	await _wait(15.0)
	_say("markers: after 21 seconds he is gone from the map", map.sightings.list().is_empty())
	# the trenches: he stands in one that is in sight, then in one that is not
	var near := -1
	var away := -1
	for st: Dictionary in s.trench_map.stretches:
		var line: PackedVector2Array = st["line"]
		f._put(foe, line[line.size() / 2])
		if s.trench_map.stretch_at(line[line.size() / 2]) != st["id"]:
			continue
		if f._sees(me, foe):
			near = st["id"]
		else:
			away = st["id"]
	for id: int in [near, away]:
		var l2: PackedVector2Array = s.trench_map.stretches.filter(func(e: Dictionary) -> bool: return e["id"] == id)[0]["line"]
		f._put(foe, l2[l2.size() / 2])
		foe["way"] = PackedVector2Array()
		f.goal = l2[l2.size() / 2]
		await _wait(1.0)
		if id == near:
			_say("trenches: one with an enemy in sight in it is shown as his", map.holder_of(near) == "enemy")
		else:
			_say("trenches: one with an enemy in it whom nobody sees still reads \"nobody seen in it\"", map.holder_of(away) == "empty")
	foe["up"] = false


## A fight of about three minutes with a strike in it, watched four times a second.
func _whole_fight() -> void:
	await _start(13)
	await _wait(40.0)
	var f: Node = s.fight
	s.skirmish.begin_attack()
	var looks := 0
	var wrong := 0
	var unseen := 0
	var counted := false
	var struck := false
	var circle := 0.0
	var at := Vector2.ZERO
	for i in 4 * 170:
		await _wait(0.25)
		if s.skirmish.rules.winner != "":
			break
		var shown := {}
		for id: int in map.sightings._marks:
			var e: Dictionary = map.sightings._marks[id]
			shown[id] = true
			if f._t == e["t"] and not e["by"].is_empty() and e["man"]["up"] and e["by"]["up"]:
				looks += 1
				wrong += int(not f._sees(e["by"], e["man"]))
		for m: Dictionary in f.men:
			unseen += int(m["side"] == "vm" and m["up"] and not shown.has(m["node"].get_instance_id()))
		for e: Dictionary in map.sightings.groups(15.0):
			counted = counted or e.has("count") or e.has("n") or e.has("men")
		if not struck and i > 60 and s.strikes.why("mortar81") == "" and not map.sightings.groups(15.0).is_empty():
			var p: Vector3 = map.sightings.groups(15.0)[0]["at"]
			at = Vector2(p.x, p.z)
			map.call_in("mortar81")
			var purse: float = s.skirmish.rules.points["fr"]
			struck = map.fire_at(map.to_screen(at))
			circle = s.strikes.danger_m("mortar81")
			_say("strike: it is paid at once, and its danger circle with a countdown is on the map", struck and is_equal_approx(s.skirmish.rules.points["fr"], purse - 50.0) and map.danger_zones().size() == 1)
			var far_out := false
			for r: Array in s.strikes.rounds:
				far_out = far_out or (r[1] as Vector2).distance_to(at) + r[2] > circle
			_say("strike: no round can reach outside the circle", not far_out and s.strikes.rounds.size() == 4)
	_say("fight: each enemy marked as seen was in the sight of the man who reported him", looks > 100 and wrong == 0, "%d looks, %d wrong" % [looks, wrong])
	_say("fight: there were enemies the map did not show", unseen > 0, "%d times, counted 4 times a second" % unseen)
	_say("fight: no marker says how many men it stands for", not counted)
	_say("fight: a strike was fired", struck)


func _lost() -> void:
	await _start(14)
	for m: Dictionary in s.fight.men:
		m["up"] = false
	s.skirmish.begin_attack()
	var seconds := 0
	while s.skirmish.rules.winner == "" and seconds < 400:
		await _wait(1.0)
		seconds += 1
	_say("end: with nobody defending, the Viet Minh take the summit, hold it for 2 minutes and win", s.skirmish.rules.winner == "vm" and s.skirmish.rules.reason == "summit" and "VIET MINH WIN" in s.end_screen.text, "after %d s" % seconds)
