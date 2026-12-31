extends CanvasLayer
## FROM THE GAME. THE TACTICAL MAP. The battle goes on while it is open.
##
##   TAB opens and closes it, Esc closes it          wheel: nearer and further     drag with the left or middle button: move the map
##   click a unit (its box or one of its men), or 1 to 9     picks it; a click on empty ground lets it go
##   right click               the picked unit goes there; it decides itself whether that means defend or attack (unit_paths.gd)
##   SHIFT + right click       one more point behind the ones it has: it follows the path
##   ALT held                  stay exactly here, no search for cover (with Shift too: the end of the path)
##   L                         the legend away and back
##   click a strike below      the mouse carries its danger circle; a click on the map fires it, right click or Esc lets it be
##
## Its look: a bar at the top, the map over the whole width with the legend
## on it, and below it a card for every unit and a row of what can be called in.
##
## What it shows is only what the player's side knows:
##   units     a blue box with the unit's number and how many men are up, and a dot for every man; a card with task and weapons, which flashes when half the men or
##             more are down
##   enemies   a red diamond with the kind under it (rifles, machine gun ...) where some are seen now; a gray one that fades out where they were last seen, with how
##             long ago; the others not at all. Men of one kind near each other are ONE marker, never a number (enemy_sightings.gd groups())
##   trenches  every stretch in the colour of who holds it as the side knows it (holder() in stand_in/hill.gd). In the game the soldier code keeps it and asks only the
##             two men nearest to an enemy; where any other man sees or saw one in a trench (his marker lies in it) the stretch counts as his too
##   the hill  machine gun nests, both sides' spawn areas (the markers of the scene), wire where the scene has some, the summit the attacker has to hold, and
##             the danger zones of strikes with the seconds to go (add_strike())
##
## TICKETS, POINTS, SUMMIT, PRICES come from the skirmish (stand_in/skirmish.gd, settings data/skirmish.json), handed over with use_skirmish(). This file only reads
## them, and calls men through its call_men(). A hill without a skirmish says so in the bar. Better units are gray until their setting "ready" is true.
## STRIKES are fired by the node `guns` (stand_in/strikes.gd), numbers in data/base_game.json, "strikes"; without that node they are gray.
## Everything goes through click_at() and order_at(), which take a place on the map; the mouse calls them and so can a test.

const LookData := preload("res://map/base_data.gd")
const Paths := preload("res://map/unit_paths.gd")
const Sightings := preload("res://map/enemy_sightings.gd")
const Markers := preload("res://map/map_markers.gd")
const Data := preload("res://map/base_data.gd")
const SHADER := preload("res://map/tactical_map.gdshader")
const SETTINGS := "res://data/skirmish.json"   # (read for the price list also on a hill without a skirmish)

const SIDE := "fr"
const VIEW_LEAST := 40.0       # metres from top to bottom, nearest
const EDGE_M := 75.0           # so much ground round the trenches and spawn points is shown at first (the enemy comes over it)
const DRAG_PX := 6.0
const PICK_PX := 11.0          # a click this near one of its men picks a unit
const TOP_H := 42.0            # height of the bar and of the lower part, for a window 720 high
const PANEL_H := 208.0
const CARD_W := 214.0
const CARD_H := 84.0
const CALL_H := 50.0
const HALF := 0.5              # so many of the men lost: the card flashes
const FLASH_S := 1.1
const FLAG := Vector2(34, 22)      # the flags on the spawn areas, for a window 720 high (the sizes are guesses)
const FLAG_MAIN := Vector2(48, 32)     # the one at the main French spawn, where units come in: bigger, like the 12 m one on the hill
const PENNANT := 1.4           # the pennant at the end of a unit's way is drawn this much bigger (a guess)
const NAME_H := 1.25           # height of a line of words, for its size
const GROUP_M := 15.0          # enemies of one kind this near each other are one marker (a guess; more when the map is far out, so that markers do not cover each other)
const GROUP_PX := 44.0
const STRIKE_OVER_S := 6.0     # the danger zone stays this long after the first round is due, when nobody says when the last one is (a guess)
const SETTLED := 0.6           # so many of the men on their places: the unit counts as in position (in a fight some always change theirs)

const C_HOLD := {"friendly": Color(0.33, 0.62, 0.95), "enemy": Color(0.86, 0.20, 0.15), "contested": Color(0.98, 0.62, 0.12), "empty": Color(0.87, 0.82, 0.68)}
const HOLD_WORDS := {"friendly": "held by us", "enemy": "held by the enemy", "contested": "contested", "empty": "nobody seen in it"}
const C_UNIT := Color(0.13, 0.30, 0.58)
const C_PICKED := Color(1.0, 0.93, 0.45)
const C_ENEMY := Color(0.86, 0.16, 0.12)
const C_LOST := Color(0.72, 0.72, 0.72)
const C_DARK := Color(0.09, 0.08, 0.06)
const C_WORDS := Color(0.93, 0.90, 0.82)
const C_BACK := Color(0.137, 0.149, 0.122)     # (this and the next ones: the panels)
const C_LINE := Color(0.227, 0.239, 0.2)
const C_LABEL := Color(0.725, 0.714, 0.667)
const C_FRENCH := Color(0.357, 0.561, 0.851)
const C_VIET := Color(0.878, 0.478, 0.373)
const C_POINTS := Color(0.914, 0.769, 0.416)
const C_WARN := Color(0.957, 0.635, 0.38)
const C_STRIKE := Color(0.93, 0.36, 0.05)
const C_DUG := Color(0.55, 0.20, 0.14)         # the Viet Minh approach trenches
const C_NEST := Color(0.36, 0.60, 0.98)

const GUN_WORDS := {"mas36": "MAS-36 rifles", "carbine": "M1 carbines", "garand": "Garand rifles", "mat49": "MAT-49 submachine guns", "thompson": "Thompsons", "sten": "Stens", "mas49": "MAS-49 rifles", "mas36_cr39": "MAS-36 CR39 rifles", "mas36_lg48": "MAS-36 LG48 rifles",
	"carbine_m1a1": "M1A1 carbines",
	"fm2429": "FM 24/29 machine guns", "m1919": "M1919 machine guns"}
var sc: Node                   # the scene with the fight (hill_scene.gd)
var paths: Node
var sightings: Node
var is_open := false
var picked := -1               # number of the unit (u["id"]), -1: none
var said := ""                 # the last thing the map told the player
var view := Rect2()            # the part of the world shown, x and z
var title := ""
var sk: Node                   # the skirmish (stand_in/skirmish.gd), null when this fight has none
var settings := {}             # its settings; without a skirmish the file's, for the price list only
var strikes: Array = []        # [{"name", "at": Vector2, "m", "t": the fight's time when it lands, "over": when its circle goes}]
var targets: Array = []        # [{"at": Vector2, "name"}]: crosses with a name (the fire support range)
var guns: Node                 # who fires them (stand_in/strikes.gd), null: nobody
var aiming := ""               # the strike whose circle the mouse carries
var aim_px := Vector2.INF      # where the mouse is on the map
var setup_phase: Node          # the setup phase of the full game; not in this excerpt
var legend := true
var names_drawn: Array = []    # what place_names() gave last, and how many names had no room (for checks)
var left_out := 0
var _names: Array = []         # the names of this frame
var _soft: Array = []          # Rect2 of the signs a name should rather not cover
var _marks: Array = []         # Rect2 of the enemies' markers: an enemy's name never covers one
var steady := false            # (for pictures: what flashes stays bright)
var _root: Control
var _ground: ColorRect
var _map: Control
var _top: Control
var _panel: Control
var _bold: FontVariation
var _press := Vector2.INF
var _dragged := false
var _marked_in := {}
var _marked_at := -1

signal toggled(open: bool)


func setup(scene: Node, the_title := "") -> void:
	sc = scene
	title = the_title
	if FileAccess.file_exists(SETTINGS):
		settings = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS))
	_bold = FontVariation.new()
	_bold.base_font = ThemeDB.fallback_font
	_bold.variation_embolden = 0.7
	layer = 50
	sightings = Sightings.new()
	sightings.name = "Sightings"
	add_child(sightings)
	sightings.setup(sc.fight)
	paths = Paths.new()
	paths.name = "Paths"
	add_child(paths)
	paths.setup(sc.fight, sightings)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_ground = ColorRect.new()
	_ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ground.material = _ground_mat()
	_root.add_child(_ground)
	_map = Control.new()
	_map.clip_contents = true
	_map.draw.connect(_draw_map)
	_map.gui_input.connect(_on_mouse)
	_root.add_child(_map)
	_top = Control.new()
	_top.draw.connect(_draw_top)
	_root.add_child(_top)
	_panel = Control.new()
	_panel.draw.connect(_draw_panel)
	_panel.gui_input.connect(_on_panel)
	_root.add_child(_panel)
	_root.resized.connect(_lay_out)
	_root.visible = false
	_lay_out()
	show_all()


## The skirmish whose tickets, points and summit are shown, and through which men are called.
func use_skirmish(skirmish: Node) -> void:
	sk = skirmish
	settings = sk.settings
	title = sk.settings["title"]
	sk.ended.connect(func(_score: Dictionary) -> void:
		if is_open:
			toggle())   # (the score screen lies under the map)


func _ground_mat() -> ShaderMaterial:
	var g: RefCounted = sc.g
	var img := Image.create_from_data(g.N, g.N, false, Image.FORMAT_RF, (g.orig as PackedFloat32Array).to_byte_array())   # (the ground before the trenches were cut: they are drawn on top)
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("heights", ImageTexture.create_from_image(img))
	m.set_shader_parameter("land_from", Vector2(g.X0, g.Z0))
	m.set_shader_parameter("land_n", float(g.N))
	return m


## Words and markers grow with the window (it is played on a TV too).
func _k() -> float:
	return clampf(_root.size.y / 720.0, 0.8, 3.0)


func _lay_out() -> void:
	var k := _k()
	_top.position = Vector2.ZERO
	_top.size = Vector2(_root.size.x, TOP_H * k)
	var h := maxf(_root.size.y - (TOP_H + PANEL_H) * k, 50.0)
	for c: Control in [_ground, _map]:
		c.position = Vector2(0, TOP_H * k)
		c.size = Vector2(_root.size.x, h)
	_panel.position = Vector2(0, TOP_H * k + h)
	_panel.size = Vector2(_root.size.x, PANEL_H * k)
	if view.has_area():
		look(view.get_center(), view.size.y)


## All trenches and both sides' spawn areas, with some ground round them.
func show_all() -> void:
	var r := Rect2()
	for s: Dictionary in sc.trench_map.stretches:
		for q: Vector2 in s["line"]:
			r = Rect2(q, Vector2.ZERO) if not r.has_area() and r.position == Vector2.ZERO else r.expand(q)
	for u: Dictionary in my_units():
		r = r.expand(Vector2(u["spawn"]["at"].x, u["spawn"]["at"].z))
	r = r.grow(EDGE_M)
	for a: Dictionary in spawn_areas():
		r = r.merge((a["area"] as Rect2).grow(6.0))
	for p: RefCounted in _enemy_trenches():   # (the bigger map: their joined line, not the approaches)
		if str(p.name).begins_with("VM line"):
			r = r.merge((p.box as Rect2).grow(6.0))
	r = r.intersection(Rect2(sc.g.X0, sc.g.Z0, sc.g.N - 1, sc.g.N - 1))
	look(r.get_center(), maxf(r.size.y, r.size.x * _map.size.y / _map.size.x))


## Shows `metres` of ground from top to bottom round the place `mid`.
func look(mid: Vector2, metres: float) -> void:
	var land := Rect2(sc.g.X0, sc.g.Z0, sc.g.N - 1, sc.g.N - 1)
	var h := clampf(metres, VIEW_LEAST, land.size.y * 1.1)
	var size := Vector2(h * _map.size.x / _map.size.y, h)
	view = Rect2(mid.clamp(land.position, land.end) - size * 0.5, size)
	(_ground.material as ShaderMaterial).set_shader_parameter("view", Vector4(view.position.x, view.position.y, view.size.x, view.size.y))
	_map.queue_redraw()


func to_screen(q: Vector2) -> Vector2:
	return (q - view.position) / view.size * _map.size


func to_world(at: Vector2) -> Vector2:
	return view.position + at / _map.size * view.size


func _px(at: Vector3) -> Vector2:
	return to_screen(Vector2(at.x, at.z))


# ------------------------------------------------------------------ units and orders

func toggle() -> void:
	is_open = not is_open
	_root.visible = is_open
	aiming = ""
	_press = Vector2.INF
	toggled.emit(is_open)


func my_units() -> Array:
	return (sc.fight.units as Array).filter(func(u: Dictionary) -> bool: return u["side"] == SIDE and not (u["men"] as Array).is_empty())


func men_up(u: Dictionary) -> Array:
	return Paths.up(u, sc.fight)


## The picked unit, {} when there is none.
func unit_picked() -> Dictionary:
	for u: Dictionary in my_units():
		if u["id"] == picked and not men_up(u).is_empty():
			return u
	return {}


## The boxes of all units with men up: [{"u", "box": Rect2 on the map, "mid": Vector2}]. A box stands over the middle of its men, higher up when it would
## cover some of them and there is room for that; boxes do not cover each other.
func boxes() -> Array:
	var out: Array = []
	var size := Vector2(74, 26) * _k()
	for u: Dictionary in my_units():
		var ms := men_up(u)
		if ms.is_empty():
			continue
		var at: Array = ms.map(func(m: Dictionary) -> Vector2: return _px((m["node"] as Node3D).global_position))
		var mid: Vector2 = at.reduce(func(a: Vector2, q: Vector2) -> Vector2: return a + q, Vector2.ZERO) / ms.size()
		var box := Rect2(mid - Vector2(size.x * 0.5, size.y + 16.0 * _k()), size)
		for up in 10:
			var higher := Rect2(box.position - Vector2(0, up * 8.0 * _k()), size)
			if not at.any(func(q: Vector2) -> bool: return higher.grow(4.0 * _k()).has_point(q)):
				box = higher
				break
		box.position = box.position.clamp(Vector2.ZERO, (_map.size - size).max(Vector2.ZERO))
		while true:
			var hit := out.filter(func(e: Dictionary) -> bool: return (e["box"] as Rect2).intersects(box))
			if hit.is_empty():
				break
			box.position.y = (hit[0]["box"] as Rect2).position.y - size.y - 4.0 * _k()   # (upward: the men stay in sight below)
		out.append({"u": u, "box": box, "mid": mid})
	return out


## The unit at a place on the map: its box, or the nearest of its men within PICK_PX. {} when there is none.
func unit_at(at: Vector2) -> Dictionary:
	for e: Dictionary in boxes():
		if (e["box"] as Rect2).has_point(at):
			return e["u"]
	var best := {}
	var bd := PICK_PX * _k()
	for u: Dictionary in my_units():
		for m: Dictionary in men_up(u):
			var d := _px((m["node"] as Node3D).global_position).distance_to(at)
			if d < bd:
				bd = d
				best = u
	return best


## A click on the map: picks the unit there, or none.
func click_at(at: Vector2) -> void:
	if aiming != "":
		fire_at(at)
		return
	var u := unit_at(at)
	picked = -1 if u.is_empty() else int(u["id"])
	said = "" if u.is_empty() else "%s picked." % name_of(u)


## A right click on the map: an order for the picked unit. True when one was given.
func order_at(at: Vector2, alt := false, shift := false) -> bool:
	var u := unit_picked()
	if u.is_empty():
		said = "Click a unit first."
		return false
	var q := to_world(at)
	if not _on_land(q):
		said = "That is off the map."
		return false
	if setup_phase != null and setup_phase.on and not setup_phase.allowed(q):
		said = setup_phase.too_far()
		return false
	paths.give(u, Vector3(q.x, sc.g.at(q.x, q.y), q.y), alt, shift)
	said = "%s: %s%s." % [name_of(u), "one more point" if shift else "go there", " and stay exactly there" if alt else ""]
	return true


## "Legion 3": the kind of troops and the number on its box, which is also its key; "Unit 3" when the unit has no kind. (The soldier code numbers both sides
## together, so its own names have gaps.)
func name_of(u: Dictionary) -> String:
	for i in my_units().size():
		if is_same(my_units()[i], u):
			return "%s %d" % [u.get("type", "Unit"), i + 1]
	return str(u["name"]).capitalize()


## What a unit is doing, in words.
func doing(u: Dictionary) -> String:
	var ms := men_up(u)
	if ms.is_empty():
		return "nobody left"
	if ms.any(func(m: Dictionary) -> bool: return m.has("cl")):
		return "clearing the trench"
	var left: Array = paths.points_left(u)
	if left.is_empty():
		return "no order"
	if left.size() == 1 and ms.filter(func(m: Dictionary) -> bool: return Paths.on_place(m)).size() >= SETTLED * ms.size():
		return "staying exactly there" if u["order"] == "exact" else "in position"
	var path: Dictionary = paths.path_of(u)
	return ("attacking" if u["order"] == "attack" else "on the way") + ("" if path.is_empty() or (path["legs"] as Array).size() < 2 else ", point %d of %d" % [int(path["k"]) + 1, (path["legs"] as Array).size()])


## The guns of the men who are up, the commonest first, in words.
func weapons(u: Dictionary) -> String:
	var n := {}
	for m: Dictionary in men_up(u):
		n[m["gun"]] = int(n.get(m["gun"], 0)) + 1
	var row := n.keys()
	row.sort_custom(func(a: String, b: String) -> bool: return n[a] > n[b])
	return ", ".join(row.map(func(g: String) -> String: return GUN_WORDS.get(g, g)))


## Half the men or more are down.
func half_lost(u: Dictionary) -> bool:
	var all: int = (u["men"] as Array).size()
	return all > 0 and all - men_up(u).size() >= HALF * all


## "fr", or the troops of a unit called in later ("legion", "paras"): whose flag its card has. The soldier code has only the first so far.
static func nation_of(u: Dictionary) -> String:
	return str(u.get("kind", "fr")) if u.get("kind", "line") != "line" else "fr"


## The Viet Minh approach trenches of the bigger map, [] on the others. The French saw them being dug, so they are on the map (a guess).
func _enemy_trenches() -> Array:
	return sc.map.get("more_pieces") if sc.map.get("more_pieces") is Array else []


func map_top() -> float:
	return _map.position.y


## Both sides' spawn areas, the markers of the scene: [{"name", "side", "area": Rect2 in metres}]. On the bigger map the Viet Minh starts lie out of sight and
## are not on the map.
func spawn_areas() -> Array:
	var out: Array = []
	for e: Array in [["fr", Markers.FRENCH, "French "], ["fr", Markers.BUNKER, "French "], ["vm", Markers.VIET_MINH, "Viet Minh "]]:
		for m: Dictionary in Markers.list(sc.map, e[1]):
			if e[0] == "vm" and not _enemy_trenches().is_empty():
				continue
			var size: Vector2 = (m["size"] as Vector2).max(Vector2(4, 4))
			out.append({"name": str(m["name"]).trim_prefix(e[2]), "side": e[0], "area": Rect2(Vector2(m["at"].x, m["at"].z) - size * 0.5, size)})
	return out


## The wire of the scene, [from, to] of each section. [] when there is none.
func wire() -> Array:
	var st: Variant = sc.map.get("structures")
	return st.wire if st is Node and st.get("wire") is Array else []


## A strike that is on its way: its danger zone is shown until it has landed. `at`: x and z. `last_in_s`: when its last round lands.
func add_strike(nm: String, at: Vector2, danger_m: float, lands_in_s: float, last_in_s := -1.0) -> void:
	strikes.append({"name": nm, "at": at, "m": danger_m, "t": sc.fight._t + lands_in_s, "over": sc.fight._t + (last_in_s + 1.0 if last_in_s >= 0.0 else lands_in_s + STRIKE_OVER_S)})


## Fires the strike the mouse carries on a place of the map. When it can no longer be paid nothing happens but a word.
func fire_at(at: Vector2) -> bool:
	var q := to_world(at)
	if not _on_land(q):
		said = "That is off the map."
		return false
	var id := aiming
	var e: Dictionary = guns.kinds()[id]
	var why: String = guns.why(id)
	aiming = ""
	if why == "" and guns.call_strike(id, Vector3(q.x, sc.g.at(q.x, q.y), q.y)):
		said = "%s called for %d points. The first round lands in %d s." % [e["name"], int(e["points"]), int(e["lands_s"])]
		return true
	said = "%s: %s." % [e["name"], why]
	return false


func _on_land(q: Vector2) -> bool:
	return Rect2(sc.g.X0, sc.g.Z0, sc.g.N - 1, sc.g.N - 1).has_point(q)


func _cancel() -> void:
	said = "%s not fired, nothing paid." % guns.kinds()[aiming]["name"]
	aiming = ""


## What stands beside the circle while you aim: [words, own men inside].
func aim_words() -> Array:
	var q := to_world(aim_px)
	var e: Dictionary = guns.kinds()[aiming]
	var n: int = guns.own_men_in(q, guns.danger_m(aiming))
	return ["%s: %s" % [e["name"], "NOBODY OF YOURS INSIDE" if n == 0 else ("1 OF YOUR MEN INSIDE" if n == 1 else "%d OF YOUR MEN INSIDE" % n)], n]


## The strikes still to show, and the words for each: "81 mm mortar: danger zone 30 m, lands in 0:25".
func danger_zones() -> Array:
	strikes = strikes.filter(func(e: Dictionary) -> bool: return sc.fight._t < float(e["over"]))
	return strikes.map(func(e: Dictionary) -> Dictionary:
		var s: float = float(e["t"]) - sc.fight._t
		return {"at": e["at"], "m": e["m"], "s": s, "words": "%s: danger zone %d m, %s" % [e["name"], int(e["m"]), "lands in " + clock(ceilf(s)) if s > 0.0 else "LANDING NOW"], "short": "%s: %s" % [e["name"], clock(ceilf(s)) if s > 0.0 else "LANDING NOW"]})


## What can be called in: the units of the settings, then the strikes: [{"id", "strike", "name", "line", "points", "guess", "why"}]. "why": the reason it can not be
## called now, "" when it can.
func calls() -> Array:
	var out: Array = []
	var me: Dictionary = settings.get("defender", {})
	var full: int = int(me.get("unit_men", 0))
	var free: int = mini(full, sk.can_call(SIDE)) if sk != null else 0
	for id: String in me.get("kinds", {}):
		var kind: Dictionary = me["kinds"][id]
		var why := ""
		if not kind["ready"]:
			why = "not built yet"
		elif sk == null:
			why = "no skirmish here"
		elif not sc.fight.running or sk.rules.winner != "":
			why = "the fight is over"
		elif free <= 0:
			why = "too many men up"
		elif float(sk.rules.points[SIDE]) < sk.rules.price(SIDE, id, free):
			why = "too few points"
		# (fewer men than a full unit cost less; the card says what you would really get)
		var less: bool = kind["ready"] and free > 0 and free < full
		out.append({"id": id, "strike": false, "name": kind["name"], "line": "%d men%s" % [free if less else full, ", no room for more" if less else ""], "points": sk.rules.price(SIDE, id, free) if less else int(kind["points"]), "guess": false, "why": why})
	var given: Dictionary = settings["strikes"] if settings.has("strikes") else Data.part("strikes")
	for id: String in given:
		if id == "from":
			continue
		var e: Dictionary = given[id]
		var line := "%d rounds in %d s" % [int(e["rounds"]), int(e["lands_s"])]
		if guns != null:
			line += ", circle %d m" % ceili(guns.danger_m(id))
		out.append({"id": id, "strike": true, "name": e["name"], "line": line, "points": int(e["points"]), "guess": false, "why": guns.why(id) if guns != null else "no guns here"})
	return out


## Calls one of calls(). Returns how many men came. A new unit is picked at once, so that the next right click sends it on.
func call_in(id: String) -> int:
	for e: Dictionary in calls():
		if e["id"] != id:
			continue
		if e["why"] != "":
			said = "%s: %s." % [e["name"], e["why"]]
			return 0
		if e["strike"]:
			aiming = id
			said = "%s: click on the map where it shall land. Right click or Esc: not after all." % e["name"]
			return 0
		aiming = ""
		var n: int = sk.call_men(SIDE, int(settings["defender"]["unit_men"]), "", "", id)
		said = "%s: nobody came." % e["name"]
		if n > 0:
			var u: Dictionary = my_units()[-1]
			picked = u["id"]
			said = "%s called, %d men. Right click where they shall go." % [name_of(u), n]
		return n
	return 0


static func clock(s: float) -> String:
	return "%d:%02d" % [int(s) / 60, int(s) % 60]


func weather_words() -> String:
	return str(settings["weather"]) if sk != null and settings.has("weather") else "Day, clear"   # (no weather in this excerpt)


## What the bar at the top says (and what a check reads).
func bar() -> Dictionary:
	var out := {"title": title, "weather": weather_words(), "time": "no limit", "state": "BEFORE THE ATTACK"}
	var f: Node = sc.fight
	if sk == null:
		if sc.wave_clock > 0.0 or f.men.any(func(m: Dictionary) -> bool: return m["side"] != SIDE):
			out["state"] = "RUNNING" if f.running else "OVER"
		return out
	var r: RefCounted = sk.rules
	out["state"] = "OVER" if r.winner != "" else ("RUNNING" if sk.started_at >= 0.0 else "BEFORE THE ATTACK")
	for which: String in ["fr", "vm"]:
		out[which] = {"name": r.side(which)["name"], "left": r.tickets(which), "of": int(r.side(which)["tickets"])}
	out["summit"] = {"s": r.hold, "of": float(settings["summit"]["hold_s"]), "who": r.summit}
	out["points"] = int(r.points[SIDE])
	out["points_words"] = "+%d/10 s, +%d/kill" % [int(settings["points"]["every_10_s"]), int(settings["points"]["per_kill"])]
	if r.time_left() != INF:
		out["time"] = clock(r.time_left())
	return out


# ------------------------------------------------------------------ keys and mouse

func _input(ev: InputEvent) -> void:
	if not ev is InputEventKey or not ev.pressed or ev.echo or sc == null:
		return
	if is_open and aiming != "" and ev.keycode == KEY_ESCAPE:
		_cancel()
	elif ev.keycode == KEY_TAB or is_open and ev.keycode == KEY_ESCAPE:
		toggle()
	elif is_open and ev.keycode >= KEY_1 and ev.keycode <= KEY_9:
		var us := my_units()
		var i: int = ev.keycode - KEY_1
		if i < us.size() and not men_up(us[i]).is_empty():
			picked = us[i]["id"]
			said = "%s picked." % name_of(us[i])
	elif is_open and ev.keycode == KEY_L:
		legend = not legend
	else:
		return
	get_viewport().set_input_as_handled()


func _on_mouse(ev: InputEvent) -> void:
	if ev is InputEventMouse:
		aim_px = ev.position
	if ev is InputEventMouseButton:
		if ev.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE]:
			if ev.pressed:
				_press = ev.position
				_dragged = false
			else:
				if ev.button_index == MOUSE_BUTTON_LEFT and _press != Vector2.INF and not _dragged:
					click_at(ev.position)
				_press = Vector2.INF
		elif ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
			if aiming != "":
				_cancel()
			else:
				order_at(ev.position, ev.alt_pressed, ev.shift_pressed)
		elif ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var q := to_world(ev.position)
			look(view.get_center(), view.size.y * (0.85 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 0.85))
			look(view.get_center() + q - to_world(ev.position), view.size.y)   # (the ground under the mouse stays there)
	elif ev is InputEventMouseMotion and _press != Vector2.INF:
		_dragged = _dragged or ev.position.distance_to(_press) > DRAG_PX
		if _dragged:
			look(view.get_center() - ev.relative / _map.size * view.size, view.size.y)
	else:
		return
	_map.accept_event()


## A click on a card picks its unit; one on the row below calls.
func _on_panel(ev: InputEvent) -> void:
	if not ev is InputEventMouseButton or not ev.pressed or ev.button_index != MOUSE_BUTTON_LEFT:
		return
	for e: Dictionary in cards():
		if (e["box"] as Rect2).has_point(ev.position) and not men_up(e["u"]).is_empty():
			picked = e["u"]["id"]
			said = "%s picked." % name_of(e["u"])
	for e: Dictionary in call_cards():
		if (e["box"] as Rect2).has_point(ev.position):
			call_in(e["id"])
	_panel.accept_event()


func _process(_delta: float) -> void:
	if is_open:
		_top.queue_redraw()
		_map.queue_redraw()
		_panel.queue_redraw()


# ------------------------------------------------------------------ the picture

func _draw_map() -> void:
	var k := _k()
	var font := ThemeDB.fallback_font
	var m_px := _map.size.y / view.size.y     # pixels a metre
	for c: Array in sc.craters:
		_map.draw_circle(to_screen(Vector2(c[0], c[1])), float(c[2]) * m_px, Color(0.20, 0.17, 0.10, 0.35))
	_names.clear()
	_soft.clear()
	_marks.clear()
	if setup_phase != null and setup_phase.on:
		setup_phase.draw_zone(_map, to_screen)
	_draw_wire(m_px)
	_draw_enemy_trenches(m_px)
	_draw_trenches(m_px)
	_draw_summit(m_px)
	_draw_nests(m_px)
	_draw_spawns()
	_draw_strikes(m_px)
	_draw_enemies(m_px)
	var now := unit_picked()
	for u: Dictionary in my_units():
		if not men_up(u).is_empty() and (now.is_empty() or not is_same(u, now)):
			_draw_path(u, false)
	if not now.is_empty():
		_draw_path(now, true)
	for u: Dictionary in my_units():
		for m: Dictionary in men_up(u):
			var p := _px((m["node"] as Node3D).global_position)
			_map.draw_circle(p, 4.2 * k, C_DARK)
			_map.draw_circle(p, 3.0 * k, C_PICKED if is_same(u, now) else Color(0.55, 0.78, 1.0))
	var bs := boxes()
	for e: Dictionary in bs:
		_map.draw_line(Vector2((e["box"] as Rect2).get_center().x, (e["box"] as Rect2).end.y), e["mid"], C_DARK, 2.0 * k)
	for e: Dictionary in bs:
		var box: Rect2 = e["box"]
		var on := is_same(e["u"], now)
		_map.draw_rect(box.grow(3.0 * k if on else 1.5 * k), C_PICKED if on else C_DARK)
		if half_lost(e["u"]):
			_map.draw_rect(box.grow(4.5 * k), Color(C_WARN, _flash()), false, 3.0 * k)
		_map.draw_rect(box, C_UNIT)
		var mark := Rect2(box.position, Vector2(box.size.y, box.size.y))
		_map.draw_rect(mark, Color(0.92, 0.90, 0.84))
		var no := str((my_units() as Array).find(e["u"]) + 1)
		_words(_map, font, mark, no, 19.0 * k, C_UNIT)
		_words(_map, font, Rect2(mark.end.x, box.position.y, box.size.x - mark.size.x, box.size.y), str(men_up(e["u"]).size()), 17.0 * k, Color.WHITE)
	# how far 50 m is, and north
	var o := Vector2(16.0 * k, _map.size.y - 18.0 * k)
	_map.draw_rect(Rect2(o - Vector2(6, 16) * k, Vector2(50.0 * m_px + 56.0 * k, 26.0 * k)), Color(0.93, 0.90, 0.82, 0.75))
	_map.draw_rect(Rect2(o, Vector2(50.0 * m_px, 4.0 * k)), C_DARK)
	_map.draw_string(font, o + Vector2(50.0 * m_px + 7.0 * k, 5.0 * k), "50 m", HORIZONTAL_ALIGNMENT_LEFT, -1, int(14.0 * k), C_DARK)
	var n := Vector2(_map.size.x - 24.0 * k, 30.0 * k)
	_map.draw_circle(n, 19.0 * k, Color(0.93, 0.90, 0.82, 0.75))
	_map.draw_colored_polygon(PackedVector2Array([n + Vector2(0, -15) * k, n + Vector2(6, 0) * k, n + Vector2(-6, 0) * k]), C_DARK)
	_words(_map, font, Rect2(n + Vector2(-10, 0) * k, Vector2(20, 16) * k), "N", 14.0 * k, C_DARK)
	if legend:
		_draw_legend()
	for l: Dictionary in place_names(bs):
		var y := (l["box"] as Rect2).position.y
		for line: Array in l["lines"]:
			_label(Vector2((l["box"] as Rect2).get_center().x, y + float(line[1]) * NAME_H * 0.5), line[0], line[1], l["col"], line[2])
			y += float(line[1]) * NAME_H


# ------------------------------------------------------------------ the names on the map (none under a unit's box or another name)

## Puts a name on the list for this frame. `lines`: [[words, size, bold]]; `short`: the same shorter ([]: there is none), taken where the long one has no room.
## `c`: the thing it belongs to; `off`: how far its sign reaches up, down, left and right of c, the name stands outside that. `rows`: how many lines away it may go. `rank`: 0 a strike,
## which always gets its name, 1 our own places and the summit, 2 enemies.
func _name(c: Vector2, off: Vector4, lines: Array, short: Array, col: Color, rank := 1, rows := 2) -> void:
	_names.append({"c": c, "off": off, "lines": lines, "short": short, "col": col, "rank": rank, "rows": rows})


func _size_of(lines: Array) -> Vector2:
	var out := Vector2.ZERO
	for l: Array in lines:
		out.x = maxf(out.x, ((_bold if l[2] else ThemeDB.fallback_font) as Font).get_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, int(l[1])).x)
		out.y += float(l[1]) * NAME_H
	return out


## Words at `box` would be read as the name of another thing than n: that one is nearer.
func _nearer_to_another(n: Dictionary, box: Rect2) -> bool:
	var own := _gap(box, n["c"])
	return _names.any(func(o: Dictionary) -> bool: return not is_same(o, n) and _gap(box, o["c"]) < own)


static func _gap(box: Rect2, q: Vector2) -> float:
	return q.distance_to(q.clamp(box.position, box.end))


## The free place on the map nearest to c for words of the size w (the danger zone fills the map, so there is none beside it).
func _anywhere(c: Vector2, w: Vector2, taken: Array, all: Rect2) -> Rect2:
	var k := _k()
	var best := Rect2((c - w * 0.5).clamp(all.position, (all.end - w).max(all.position)), w)
	var least := INF
	for iy in int((all.size.y - w.y) / (14.0 * k)) + 1:
		for ix in int((all.size.x - w.x) / (30.0 * k)) + 1:
			var box := Rect2(all.position + Vector2(ix * 30.0, iy * 14.0) * k, w)
			var d := box.get_center().distance_to(c)
			if d < least and not taken.any(func(r: Rect2) -> bool: return r.intersects(box)):
				least = d
				best = box
	return best


## What no name may cover: the units' boxes, the legend, the scale and the north sign.
func _taken(bs: Array) -> Array:
	var k := _k()
	var out: Array = bs.map(func(e: Dictionary) -> Rect2: return (e["box"] as Rect2).grow(6.0 * k))
	out.append(Rect2(10.0 * k, _map.size.y - 34.0 * k, 50.0 * _map.size.y / view.size.y + 56.0 * k, 26.0 * k))
	out.append(Rect2(_map.size.x - 43.0 * k, 11.0 * k, 38.0 * k, 38.0 * k))
	if legend:
		out.append(_legend_box())
	return out


## The hill's ground on the map: beside it is only dark.
func hill_box() -> Rect2:
	var from := to_screen(Vector2(sc.g.X0, sc.g.Z0))
	return Rect2(from, to_screen(Vector2(sc.g.X0 + sc.g.N - 1, sc.g.Z0 + sc.g.N - 1)) - from)


## Finds a place for every name of the list, the lowest rank first: under its sign, above it, beside it, then a line further off. A place on a unit's box, on
## another name or over the edge of the hill or of the map does not count; one on a flag, a gun nest or an enemy's marker or nearer to the sign of another name only when
## there is nothing better, and an enemy's name never lies on a marker or nearer to another sign. A name without a place is left
## out (its sign stays), but never that of a strike. Returns what is drawn: [{"box", "lines", "col"}].
func place_names(bs: Array) -> Array:
	var k := _k()
	var taken := _taken(bs)
	var window := Rect2(Vector2.ZERO, _map.size).grow(-3.0 * k)
	var field := window.intersection(hill_box().grow(-2.0 * k))
	var out: Array = []
	left_out = 0
	var row_of: Array = []
	for rank in 3:
		row_of.append_array(_names.filter(func(n: Dictionary) -> bool: return n["rank"] == rank))
	for n: Dictionary in row_of:
		var c: Vector2 = n["c"]
		var off: Vector4 = n["off"]
		if not Rect2(Vector2.ZERO, _map.size).grow(off.x if n["rank"] == 0 else 0.0).has_point(c):
			continue
		var best := {}
		var least := INF
		var all := field
		if n["rank"] == 0 and (field.size.x < _size_of(n["lines"]).x or field.size.y < _size_of(n["lines"]).y):
			all = window   # (a strike's words are never left out, also when next to nothing of the hill is in view)
		for lines: Array in [n["lines"], n["short"]]:
			if lines.is_empty():
				continue
			var w := _size_of(lines)
			if w.x > all.size.x or w.y > all.size.y:
				continue
			var spots: Array = []
			for row in int(n["rows"]):
				var far := row * 13.0 * k
				var more := row * 12.0
				spots.append_array([[Vector2(-w.x * 0.5, off.y + far), more], [Vector2(-w.x * 0.5, -off.x - w.y - far), more + 3.0],
					[Vector2(off.w, -w.y * 0.5 + far), more + 5.0], [Vector2(-off.z - w.x, -w.y * 0.5 + far), more + 5.0],
					[Vector2(0, off.y + far), more + 8.0], [Vector2(-w.x, off.y + far), more + 8.0], [Vector2(0, -off.x - w.y - far), more + 9.0], [Vector2(-w.x, -off.x - w.y - far), more + 9.0]])
			for e: Array in spots:
				var cost: float = float(e[1]) + (0.0 if is_same(lines, n["lines"]) else 10.0)
				if cost >= least:
					continue
				var box := Rect2(c + e[0], w)
				var at := box.position.clamp(all.position, (all.end - w).max(all.position))
				cost += at.distance_to(box.position) / k * 0.5
				box.position = at
				if taken.any(func(r: Rect2) -> bool: return r.intersects(box)):
					continue
				if n["rank"] == 2 and (_marks.any(func(r: Rect2) -> bool: return r.intersects(box)) or _nearer_to_another(n, box)):
					continue   # (in a crowd the lower names go: the sign in the marker tells the kind too)
				for r: Rect2 in _soft + _marks:
					cost += 14.0 if r.intersects(box) else 0.0
				if n["rank"] == 1 and cost < least and _nearer_to_another(n, box):
					cost += 30.0
				if cost < least:
					least = cost
					best = {"box": box, "lines": lines, "col": n["col"], "rank": n["rank"]}
		if best.is_empty():
			if n["rank"] != 0:
				left_out += 1
				continue
			best = {"box": _anywhere(c, _size_of(n["lines"]), taken, all), "lines": n["lines"], "col": n["col"], "rank": n["rank"]}
		taken.append((best["box"] as Rect2).grow_individual(4.0 * k, 0.5 * k, 4.0 * k, 0.5 * k))
		out.append(best)
	names_drawn = out
	return out


## 1 down to 0.35 and back, for what is to be noticed. (By the clock of the computer: it flashes in a paused fight too.)
func _flash() -> float:
	return 1.0 if steady else 0.675 + 0.325 * cos(TAU * fmod(Time.get_ticks_msec() / 1000.0, FLASH_S) / FLASH_S)


## Words on the ground, readable on light and dark; `mid`: the middle of the line.
func _label(mid: Vector2, s: String, size: float, col: Color, bold := false) -> void:
	var font: Font = _bold if bold else ThemeDB.fallback_font
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size)).x
	var at := Vector2(mid.x - w * 0.5, mid.y + size * 0.36)
	_map.draw_string_outline(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size), int(5.0 * _k()), Color(C_DARK, 0.85 * col.a))
	_map.draw_string(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size), col)


func _dashed_ring(on: Control, c: Vector2, r: float, col: Color, wide: float) -> void:
	var n := maxi(8, int(TAU * r / (11.0 * _k())))
	for i in n:
		on.draw_arc(c, r, TAU * i / n, TAU * (i + 0.6) / n, 4, col, wide, true)


func _flag(on: Control, foot: Vector2, side: String, k: float, size: Vector2, left: bool) -> void:
	var top := foot + Vector2(0, -flag_h(size)) * k
	on.draw_line(foot, top, C_DARK, 3.0 * k)
	var cloth := Rect2(top - Vector2(size.x * k if left else 0.0, 0), size * k)
	on.draw_rect(cloth.grow(1.2 * k), C_DARK)
	_cloth(on, cloth, "fr" if side == "fr" else "vm")


## The height of the pole of a flag of this size.
static func flag_h(size: Vector2) -> float:
	return size.y + 11.0


## The size of the flag of a spawn area.
func flag_size(a: Dictionary) -> Vector2:
	return FLAG_MAIN if a["side"] == SIDE and settings.has("main_spawn") and str(settings["main_spawn"]).trim_prefix("French ") == a["name"] else FLAG


## The flag itself: France, Viet Minh, and the colours of the troops that can be called one day.
func _cloth(on: Control, r: Rect2, nation: String) -> void:
	if nation == "vm":
		on.draw_rect(r, Color(0.80, 0.12, 0.12))
		var star := PackedVector2Array()
		for i in 10:
			star.append(r.get_center() + Vector2.UP.rotated(TAU * i / 10.0) * r.size.y * (0.36 if i % 2 == 0 else 0.15))
		on.draw_colored_polygon(star, Color(0.98, 0.83, 0.20))
	elif nation == "legion":   # (green and red, cut slantwise)
		on.draw_colored_polygon(PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0), r.position + Vector2(0, r.size.y)]), Color(0.09, 0.38, 0.20))
		on.draw_colored_polygon(PackedVector2Array([r.end, r.position + Vector2(r.size.x, 0), r.position + Vector2(0, r.size.y)]), Color(0.65, 0.12, 0.13))
	elif nation == "paras":
		on.draw_rect(r, Color(0.12, 0.22, 0.42))
	else:
		var w := r.size.x / 3.0
		for i in 3:
			on.draw_rect(Rect2(r.position + Vector2(w * i, 0), Vector2(w, r.size.y)), [Color(0.10, 0.25, 0.60), Color(0.93, 0.92, 0.88), Color(0.80, 0.14, 0.16)][i])


## Wire: two rows of small dots.
func _draw_wire(m_px: float) -> void:
	for w: Array in wire():
		var d: Vector2 = w[1] - w[0]
		var side := d.normalized().orthogonal()
		var n := maxi(2, int(d.length() * m_px / (5.0 * _k())))
		for i in n:
			for row: float in [-1.2, 1.2]:
				_map.draw_circle(to_screen(w[0] + d * ((i + (0.25 if row < 0.0 else 0.75)) / n) + side * row), 1.3 * _k(), C_DARK)


func _draw_summit(m_px: float) -> void:
	if sk == null:
		return
	var c := to_screen(sk.summit_at())
	var r := float(settings["summit"]["radius_m"]) * m_px
	var who: String = sk.rules.summit
	var col := C_NEST if who == "defender" else (C_HOLD["contested"] if who == "contested" else C_ENEMY)
	_map.draw_circle(c, r, Color(col, 0.20))
	_dashed_ring(_map, c, r, col, 2.5 * _k())
	var gap := r + 5.0 * _k()
	_name(c, Vector4(gap, gap, gap, gap), [["SUMMIT", 12.0 * _k(), true], ["hold zone", 10.5 * _k(), false]], [["SUMMIT", 12.0 * _k(), true]], C_WORDS, 1, 3)
	var fw: Dictionary = settings["forward_spawn"]
	var p := to_screen(Vector2(fw["at"][0], fw["at"][1]))
	_map.draw_rect(Rect2(p - Vector2(5, 5) * _k(), Vector2(10, 10) * _k()), C_DARK)
	_map.draw_rect(Rect2(p - Vector2(3.5, 3.5) * _k(), Vector2(7, 7) * _k()), C_HOLD["friendly"] if sk.forward.open else C_LOST)
	var shut := "" if sk.forward.open else ", closed"
	_soft.append(Rect2(p - Vector2(5, 5) * _k(), Vector2(10, 10) * _k()))
	_name(p, Vector4(7, 7, 8, 8) * _k(), [["your forward spawn" + shut, 10.0 * _k(), false]], [["forward spawn" + shut, 10.0 * _k(), false]], C_WORDS)


## The cloth hangs to the left of its pole when it would cover more on the right: the foot of another flag, or a machine gun nest.
func _flag_left(a: Dictionary, foot: Vector2, size: Vector2, areas: Array) -> bool:
	var k := _k()
	var signs: Array = []
	for o: Dictionary in areas:
		if not is_same(o, a):
			var f := to_screen((o["area"] as Rect2).get_center()) + Vector2(0, 8) * k
			signs.append(Rect2(f - Vector2(2.0, flag_h(flag_size(o))) * k, Vector2(4.0, flag_h(flag_size(o))) * k))
	for p: RefCounted in sc.pieces:
		if p.kind == "ring" and str(p.name).begins_with("MG"):
			signs.append(Rect2(to_screen(p.pts[0]) - Vector2(9, 9) * k, Vector2(18, 18) * k))
	var right := Rect2(foot - Vector2(0, flag_h(size) * k), size * k)
	var other := Rect2(right.position - Vector2(right.size.x, 0), right.size)
	var over := func(cloth: Rect2) -> int: return signs.filter(func(s: Rect2) -> bool: return s.intersects(cloth)).size()
	return over.call(other) < over.call(right)


func _draw_spawns() -> void:
	var k := _k()
	var areas := spawn_areas()
	for a: Dictionary in areas:
		var col := C_HOLD["friendly"] as Color if a["side"] == SIDE else C_ENEMY
		var r := Rect2(to_screen(a["area"].position), a["area"].size / view.size * _map.size)
		_map.draw_rect(r, Color(col, 0.18))
		var c: Array = [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		for i in 4:
			_map.draw_dashed_line(c[i], c[(i + 1) % 4], col, 1.8 * k, 7.0 * k)
		var foot := r.get_center() + Vector2(0, 8) * k
		var size := flag_size(a)
		var left := _flag_left(a, foot, size, areas)
		_flag(_map, foot, a["side"], k, size, left)
		_soft.append(Rect2(foot + Vector2(-2.0 - (size.x if left else 0.0), -flag_h(size) - 1.0) * k, Vector2(size.x + 4.0, flag_h(size) + 1.0) * k))
		_name(foot, Vector4(flag_h(size) + 3.0, 3, size.x + 4.0 if left else 6.0, 6.0 if left else size.x + 4.0) * k, [[a["name"], 10.5 * k, false]], [[str(a["name"]).trim_prefix("spawn ").trim_prefix("start "), 10.5 * k, false]], C_WORDS)


## Machine gun nests: a blue ring with the sign for a machine gun; the command post and the aid post by name, where the scene has them.
func _draw_nests(m_px: float) -> void:
	var k := _k()
	for p: RefCounted in sc.pieces:
		if p.kind == "ring" and str(p.name).begins_with("MG"):
			var c := to_screen(p.pts[0])
			var r := maxf((p.w + 1.2) * m_px, 9.0 * k)
			_map.draw_circle(c, r + 1.5 * k, C_DARK)
			_map.draw_circle(c, r, C_UNIT)
			_map.draw_arc(c, r, 0.0, TAU, 32, C_NEST, 2.5 * k, true)
			_sign(_map, c, "machine gun", 5.0 * k, Color.WHITE)
			_soft.append(Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0))
	var st: Variant = sc.map.get("structures")
	if st is Node:
		for b: Dictionary in st.buildings:
			if b["kind"] in ["Command post", "Aid post"]:
				_soft.append(Rect2(to_screen(b["piece"].pts[0]) - Vector2(8, 8) * k, Vector2(16, 16) * k))
				_name(to_screen(b["piece"].pts[0]), Vector4(8, 8, 10, 10) * k, [[str(b["kind"]).to_lower(), 10.0 * k, false]], [[str(b["kind"]).to_lower().trim_suffix(" post"), 10.0 * k, false]], C_WORDS)


func _draw_strikes(m_px: float) -> void:
	var k := _k()
	for e: Dictionary in targets:
		var c := to_screen(e["at"])
		for d: Vector2 in [Vector2(6, 6), Vector2(6, -6)]:
			_map.draw_line(c - d * k, c + d * k, C_PICKED, 2.5 * k)
		_name(c, Vector4.ONE * 8.0 * k, [[e["name"], 11.5 * k, true]], [[e["name"], 10.5 * k, false]], C_PICKED, 1, 3)
	for e: Dictionary in danger_zones():
		var c := to_screen(e["at"])
		var r := float(e["m"]) * m_px
		var a := 1.0 if e["s"] > 0.0 else _flash()
		_map.draw_circle(c, r, Color(C_WARN, 0.24 * a))
		_dashed_ring(_map, c, r, Color(C_STRIKE, a), 3.0 * k)
		_map.draw_circle(c, 3.5 * k, C_STRIKE)
		var gap := r + 4.0 * k
		_name(c, Vector4(gap, gap, gap, gap), [[e["words"], 12.5 * k, true]], [[e["short"], 12.5 * k, true]], Color(1.0, 0.80, 0.55), 0, 4)
	if aiming == "" or aim_px == Vector2.INF:
		return
	# the circle the mouse carries: red with your own men in it; the ring inside is where the rounds land
	var words := aim_words()
	var col := Color(1.0, 0.22, 0.15) if words[1] > 0 else C_STRIKE
	var wide: float = guns.danger_m(aiming) * m_px
	_map.draw_circle(aim_px, wide, Color(col, 0.18))
	_dashed_ring(_map, aim_px, wide, col, 3.0 * k)
	_dashed_ring(_map, aim_px, float(guns.kinds()[aiming]["spread_m"]) * m_px, Color(col, 0.6), 1.5 * k)
	_map.draw_circle(aim_px, 3.5 * k, col)
	_name(aim_px, Vector4.ONE * (wide + 4.0 * k), [[words[0], 13.5 * k, true]], [[words[0], 12.0 * k, true]], Color(1.0, 0.75, 0.65) if words[1] > 0 else Color(1.0, 0.86, 0.62), 0, 4)


## The markers of the enemies: kind, and how long ago. A marker that would cover another stands beside it. The names of those seen now find their place first.
func _draw_enemies(m_px: float) -> void:
	var k := _k()
	var stands: Array = []    # (where markers stand already)
	var gs: Array = sightings.groups(maxf(GROUP_M, GROUP_PX * k / m_px))
	gs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return not a["seen"] and b["seen"])   # (the red ones on top)
	var names: Array = []
	for e: Dictionary in gs:
		var a: float = 1.0 if e["seen"] else 0.25 + 0.65 * float(e["left"]) if float(e["left"]) > 0.15 else float(e["left"]) / 0.15 * 0.35
		var p := _px(e["at"])
		for dx: float in [0.0, 24.0, -24.0, 48.0, -48.0]:
			var q := _px(e["at"]) + Vector2(dx * k, 0)
			if not stands.any(func(o: Vector2) -> bool: return o.distance_to(q) < 22.0 * k):
				p = q
				break
		stands.append(p)
		_diamond(p, 11.0 * k, C_ENEMY if e["seen"] else C_LOST, a)
		_sign(_map, p, e["kind"], 5.0 * k, Color(1, 1, 1, a) if e["seen"] else Color(C_DARK, a))
		_marks.append(Rect2(p - Vector2(10, 10) * k, Vector2(20, 20) * k))
		names.push_front([p, [[enemy_words(e), 11.0 * k, e["seen"]]], [] if e["seen"] else [["%s, %s" % [e["kind"], clock(e["age"])], 11.0 * k, false]], Color(Color(1.0, 0.78, 0.72) if e["seen"] else C_WORDS, a)])
	for n: Array in names:
		_name(n[0], Vector4(12, 12, 13, 13) * k, n[1], n[2], n[3], 2)


## What stands under a marker: "rifles", or "rifles, seen 0:12 ago". Never how many.
static func enemy_words(e: Dictionary) -> String:
	return str(e["kind"]) if e["seen"] else "%s, seen %s ago" % [e["kind"], clock(e["age"])]


## The small sign of a kind of soldier.
func _sign(on: Control, c: Vector2, kind: String, r: float, col: Color) -> void:
	var w := r * 0.36
	if kind == "rifles":
		on.draw_line(c + Vector2(-r, -r) * 0.8, c + Vector2(r, r) * 0.8, col, w)
		on.draw_line(c + Vector2(-r, r) * 0.8, c + Vector2(r, -r) * 0.8, col, w)
	elif kind == "machine gun":
		on.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.7, r * 0.8), c + Vector2(0, -r * 0.8), c + Vector2(r * 0.7, r * 0.8)]), col, w)
	elif kind == "submachine guns":
		on.draw_line(c + Vector2(-r * 0.8, -r * 0.2), c + Vector2(r * 0.8, -r * 0.2), col, w)
		on.draw_line(c + Vector2(r * 0.1, -r * 0.2), c + Vector2(r * 0.1, r * 0.9), col, w)
	elif kind == "sappers":
		on.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.8, r * 0.7), c + Vector2(-r * 0.8, -r * 0.5), c + Vector2(r * 0.8, -r * 0.5), c + Vector2(r * 0.8, r * 0.7)]), col, w)
		on.draw_line(c + Vector2(0, -r * 0.5), c + Vector2(0, r * 0.7), col, w)
	else:
		var s := "RR" if kind == "recoilless gun" else ("M" if kind == "mortar" else "?")
		_words(on, _bold, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), s, r * 1.7, col)


func _legend_box() -> Rect2:
	return Rect2(Vector2(10, 10) * _k(), Vector2(196, 12 + 15.0 * (13 if wire().is_empty() else 14)) * _k())


## On the map, top left: what the signs and colours mean.
func _draw_legend() -> void:
	var k := _k()
	var font := ThemeDB.fallback_font
	var rows: Array = [["Trenches, as far as we know", ""]]
	for who: String in ["friendly", "enemy", "contested", "empty"]:
		rows.append([HOLD_WORDS[who], who])
	rows.append_array([["Enemies, by kind, never how many", ""], ["seen now", "seen"], ["last seen here, fades out", "lost"], ["The hill", ""], ["machine gun nest", "nest"]])   # (the kinds are written under the markers)
	if not wire().is_empty():
		rows.append(["wire", "wire"])
	rows.append_array([["our spawn area", "fr"], ["Viet Minh spawn area", "vm"] if _enemy_trenches().is_empty() else ["Viet Minh trenches", "dug"], ["strike danger zone", "strike"]])
	var at := Vector2(10, 10) * k
	_map.draw_rect(_legend_box(), Color(C_BACK, 0.9))
	var y := at.y + 17.0 * k
	for e: Array in rows:
		var c := Vector2(at.x + 20.0 * k, y - 4.0 * k)
		match e[1]:
			"seen", "lost":
				_diamond(c, 5.0 * k, C_ENEMY if e[1] == "seen" else C_LOST, 1.0)
			"nest":
				_map.draw_arc(c, 5.5 * k, 0.0, TAU, 20, C_NEST, 2.0 * k, true)
			"wire":
				for i in 5:
					_map.draw_circle(c + Vector2(-9.0 + 4.5 * i, 0) * k, 1.3 * k, C_WORDS)
			"fr", "vm":
				_cloth(_map, Rect2(c - Vector2(8, 5) * k, Vector2(16, 10) * k), e[1])
			"dug":
				_map.draw_line(c - Vector2(10, 0) * k, c + Vector2(10, 0) * k, C_DUG, 3.0 * k)
			"strike":
				_dashed_ring(_map, c, 5.5 * k, C_STRIKE, 2.0 * k)
			"":
				_map.draw_string(font, Vector2(at.x + 9.0 * k, y), e[0], HORIZONTAL_ALIGNMENT_LEFT, -1, int(11.0 * k), C_LABEL)
			_:
				_map.draw_line(c - Vector2(10, 0) * k, c + Vector2(10, 0) * k, C_HOLD[e[1]], 6.0 * k)
		if e[1] != "":
			_map.draw_string(font, Vector2(at.x + 38.0 * k, y), e[0], HORIZONTAL_ALIGNMENT_LEFT, -1, int(11.5 * k), C_WORDS)
		y += 15.0 * k


func _draw_enemy_trenches(m_px: float) -> void:
	for p: RefCounted in _enemy_trenches():
		if p.kind == "ring":
			_map.draw_circle(to_screen(p.pts[0]), maxf(p.w * m_px, 2.5), C_DUG)
		else:
			_map.draw_polyline(_line(p.pts if p.c.is_empty() else p.c), C_DUG, maxf(2.0 * p.w * m_px, 2.0))


func _draw_trenches(m_px: float) -> void:
	for p: RefCounted in sc.pieces:   # (what is no trench: ramps, gun nests, mortar pits, shelters)
		if p.kind == "ring":
			_map.draw_circle(to_screen(p.pts[0]), (p.w + 0.5) * m_px, C_DARK)
			_map.draw_circle(to_screen(p.pts[0]), p.w * m_px, Color(0.60, 0.54, 0.42))
		elif p.kind == "room":
			var r := Rect2(p.pts[0] - p.size * 0.5, p.size)
			# (a shelter is drawn as roofed earth with a thin edge; as a solid dark block it read as a hole in the map)
			_map.draw_rect(Rect2(to_screen(r.position), r.size * m_px), Color(0.60, 0.54, 0.42))
			_map.draw_rect(Rect2(to_screen(r.position), r.size * m_px), C_DARK, false, 1.5 * _k())
		elif p.kind == "ramp":
			_map.draw_polyline(_line(p.pts), Color(0.60, 0.54, 0.42), maxf(2.0 * p.w * m_px, 2.0))
	for outline: bool in [true, false]:
		for s: Dictionary in sc.trench_map.stretches:
			var wide := maxf(2.0 * float(s["half"]) * m_px, 3.0)
			var col: Color = C_DARK if outline else C_HOLD[drawn_holder(s)]
			if s["type"] == "hub":
				_map.draw_circle(to_screen(s["line"][0]), wide * 0.5 + (1.5 if outline else 0.0), col)
				continue
			var line := _line(s["line"])
			_map.draw_polyline(line, col, wide + (3.0 if outline else 0.0))
			for e: Vector2 in [line[0], line[-1]]:   # (so that two pieces that meet at a corner leave no gap)
				_map.draw_circle(e, wide * 0.5 + (1.5 if outline else 0.0), col)


## The colour of a stretch of trench: who holds it as the player's side knows it.
func colour_of(id: int) -> Color:
	return C_HOLD[holder_of(id)]


func holder_of(id: int) -> String:
	var who: String = sc.trench_map.holder(id, SIDE)
	if _marked().has(id):
		return "contested" if who in ["friendly", "contested"] else "enemy"
	return who


## The colour a stretch is drawn in. A short dead end (the way to a gun nest, a pit or a shelter) takes the colour of the trench it opens off,
## so that it does not show as a short line of its own; an enemy in it still shows. holder_of() is unchanged.
func drawn_holder(s: Dictionary) -> String:
	var who := holder_of(s["id"])
	var n: Array = s["neighbours"]
	if who in ["friendly", "empty"] and not n.is_empty() and float(s["metres"]) < float(LookData.part("look")["stub_under_m"]) and _dead_end(s):
		return holder_of(n[0])
	return who


## True when one end of the stretch meets no other stretch (the nests, pits and shelters at such ends are not stretches).
func _dead_end(s: Dictionary) -> bool:
	var line: PackedVector2Array = s["line"]
	for e: Vector2 in [line[0], line[line.size() - 1]]:
		var met := false
		for id: int in s["neighbours"]:
			var other: PackedVector2Array = sc.trench_map.stretches[id]["line"]
			for i in other.size() - 1:
				if Geometry2D.get_closest_point_to_segment(e, other[i], other[i + 1]).distance_to(e) < 2.5:
					met = true
					break
			if met:
				break
		if not met:
			return true
	return false


## The stretches with the marker of an enemy in them (worked out once a frame).
func _marked() -> Dictionary:
	if _marked_at != Engine.get_physics_frames():
		_marked_at = Engine.get_physics_frames()
		_marked_in.clear()
		for e: Dictionary in sightings.list():
			var id: int = sc.trench_map.stretch_at(Vector2(e["at"].x, e["at"].z), 0.1)
			if id >= 0:
				_marked_in[id] = true
	return _marked_in


func _line(world: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q: Vector2 in world:
		out.append(to_screen(q))
	return out


## The way still before the unit: a line over the numbered points; the last one is a flag, or a square when it is to stay exactly there.
func _draw_path(u: Dictionary, bright: bool) -> void:
	var left: Array = paths.points_left(u)
	if left.is_empty():
		return
	var k := _k()
	var col := C_PICKED if bright else Color(0.80, 0.88, 1.0, 0.55)
	var ms := men_up(u)
	var from: Vector2 = ms.reduce(func(a: Vector2, m: Dictionary) -> Vector2: return a + _px((m["node"] as Node3D).global_position), Vector2.ZERO) / ms.size()
	if not doing(u) in ["in position", "staying exactly there"]:
		for e: Dictionary in left:
			var to := _px(e["at"])
			_map.draw_line(from, to, Color(C_DARK, 0.7 * col.a), 5.0 * k)
			_map.draw_dashed_line(from, to, col, 2.5 * k, 10.0 * k)
			from = to
	for i in left.size():
		var p := _px(left[i]["at"])
		_soft.append(Rect2(p - Vector2(9, 24.0 * PENNANT) * k, Vector2(9.0 + 17.0 * PENNANT, 9.0 + 24.0 * PENNANT) * k))   # (no name on it when there is another place)
		if i < left.size() - 1:
			_map.draw_circle(p, 10.0 * k, C_DARK)
			_map.draw_circle(p, 8.0 * k, col)
			_words(_map, ThemeDB.fallback_font, Rect2(p - Vector2(10, 10) * k, Vector2(20, 20) * k), str(left[i]["n"]), 13.0 * k, C_DARK)
		elif left[i]["stay"]:
			_map.draw_rect(Rect2(p - Vector2(9, 9) * k, Vector2(18, 18) * k), C_DARK)
			_map.draw_rect(Rect2(p - Vector2(7, 7) * k, Vector2(14, 14) * k), col)
			_map.draw_rect(Rect2(p - Vector2(3, 3) * k, Vector2(6, 6) * k), C_DARK)
		else:
			var b := k * PENNANT
			_map.draw_line(p, p + Vector2(0, -22) * b, C_DARK, 3.0 * k)
			_map.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -24) * b, p + Vector2(17, -17) * b, p + Vector2(0, -10) * b]), C_DARK)
			_map.draw_colored_polygon(PackedVector2Array([p + Vector2(1.5, -21.5) * b, p + Vector2(13.5, -17) * b, p + Vector2(1.5, -12.5) * b]), col)
			_map.draw_circle(p, 3.5 * k, col)


func _diamond(p: Vector2, r: float, col: Color, a: float, on: Control = null) -> void:
	var c := on if on != null else _map
	for e: Array in [[r + 2.0, C_DARK], [r, col]]:
		c.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -e[0]), p + Vector2(e[0], 0), p + Vector2(0, e[0]), p + Vector2(-e[0], 0)]), Color(e[1], a))


func _words(on: Control, font: Font, box: Rect2, s: String, size: float, col: Color) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size)).x
	on.draw_string(font, Vector2(box.get_center().x - w * 0.5, box.get_center().y + size * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size), col)


## The bar at the top.
func _draw_top() -> void:
	var k := _k()
	var b := bar()
	var mid := _top.size.y * 0.5
	_top.draw_rect(Rect2(Vector2.ZERO, _top.size), C_BACK)
	_top.draw_line(Vector2(0, _top.size.y), _top.size, C_LINE, 2.0 * k)
	var x := 16.0 * k
	x += _put(x, "%s: DEFEND" % str(b["title"]).to_upper(), 14.0, C_WORDS, mid, true) + 22.0 * k
	if sk == null:
		_put(x, "No skirmish in this fight: no tickets, summit timer or points.", 12.0, C_LABEL, mid)
	else:
		for which: String in ["fr", "vm"]:
			var e: Dictionary = b[which]
			x += _put(x, ("TICKETS " if which == "fr" else "") + str(e["name"]).to_upper(), 10.5, C_LABEL, mid) + 7.0 * k
			var r := Rect2(x, mid - 4.0 * k, 76.0 * k, 8.0 * k)
			_top.draw_rect(r, C_LINE)
			_top.draw_rect(Rect2(r.position, Vector2(r.size.x * float(e["left"]) / maxf(e["of"], 1.0), r.size.y)), C_FRENCH if which == "fr" else C_VIET)
			x += r.size.x + 7.0 * k
			x += _put(x, "%d / %d" % [e["left"], e["of"]], 13.0, C_WORDS, mid) + 18.0 * k
		var sm: Dictionary = b["summit"]
		var held: bool = sm["who"] == "attacker"
		_put(x, "VIET MINH ON THE SUMMIT", 10.5, C_LABEL, mid - 9.0 * k)
		_put(x, "%s of %s%s" % [clock(sm["s"]), clock(sm["of"]), ", contested" if sm["who"] == "contested" else ""], 13.0, Color(C_VIET, _flash()) if held else C_WORDS, mid + 8.0 * k, held)
		x += 156.0 * k
		_put(x, "POINTS", 10.5, C_LABEL, mid - 9.0 * k)
		var w: float = _put(x, str(b["points"]), 13.0, C_POINTS, mid + 8.0 * k, true)
		x += w + 7.0 * k
		_put(x, b["points_words"], 10.5, C_LABEL, mid + 8.0 * k)
	# from the right: the state, the time left, the weather
	var font := ThemeDB.fallback_font
	var right := _top.size.x - 16.0 * k
	var sw := _bold.get_string_size(b["state"], HORIZONTAL_ALIGNMENT_LEFT, -1, int(11.0 * k)).x + 14.0 * k
	_top.draw_rect(Rect2(right - sw, mid - 10.0 * k, sw, 20.0 * k), Color(0.353, 0.165, 0.133))
	_words(_top, _bold, Rect2(right - sw, mid - 10.0 * k, sw, 20.0 * k), b["state"], 11.0 * k, Color(0.965, 0.788, 0.741))
	right -= sw + 14.0 * k
	for e: Array in [["Time left: %s" % b["time"], 13.0, C_WORDS], [b["weather"], 11.5, C_LABEL]]:
		x = right - font.get_string_size(e[0], HORIZONTAL_ALIGNMENT_LEFT, -1, int(float(e[1]) * k)).x
		_put(x, e[0], e[1], e[2], mid)
		right = x - 16.0 * k


## Writes on the bar with the middle of the line at height y, and says how wide it was.
func _put(x: float, s: String, size: float, col: Color, y: float, bold := false) -> float:
	var font: Font = _bold if bold else ThemeDB.fallback_font
	var px := int(size * _k())
	_top.draw_string(font, Vector2(x, y + px * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
	return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


## The cards of the units, one beside the other: [{"u", "no", "box": Rect2 on the lower part}]. A unit with nobody left has none.
func cards() -> Array:
	var k := _k()
	var row: Array = []
	var us := my_units()
	for i in us.size():
		row.append({"u": us[i], "no": i + 1})
	row = row.filter(func(e: Dictionary) -> bool: return not men_up(e["u"]).is_empty())
	var gap := 8.0 * k
	var w := minf(CARD_W * k, (_panel.size.x - 32.0 * k + gap) / maxf(row.size(), 1.0) - gap)
	for i in row.size():
		row[i]["box"] = Rect2(16.0 * k + i * (w + gap), 25.0 * k, w, CARD_H * k)
	return row


## calls() with the place of each on the lower part.
func call_cards() -> Array:
	var k := _k()
	var row := calls()
	var gap := 8.0 * k
	var w := (_panel.size.x - 32.0 * k + gap) / maxf(row.size(), 1.0) - gap
	for i in row.size():
		row[i]["box"] = Rect2(16.0 * k + i * (w + gap), (25.0 + CARD_H + 24.0) * k, w, CALL_H * k)
	return row


## A dark veil from the left, so that words on a flag can be read.
func _veil(r: Rect2, left: float, right: float) -> void:
	var a := Color(C_BACK, left)
	var b := Color(C_BACK, right)
	_panel.draw_polygon(PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)]), PackedColorArray([a, b, b, a]))


## The lower part: the units, what can be called in, the buttons.
func _draw_panel() -> void:
	var k := _k()
	var font := ThemeDB.fallback_font
	_panel.draw_rect(Rect2(Vector2.ZERO, _panel.size), C_BACK)
	_panel.draw_line(Vector2.ZERO, Vector2(_panel.size.x, 0), C_LINE, 2.0 * k)
	var put := func(at: Vector2, s: String, size: float, col: Color, wide := -1.0, bold := false) -> void:
		_panel.draw_string(_bold if bold else font, at, s, HORIZONTAL_ALIGNMENT_LEFT, wide, int(size * k), col, TextServer.JUSTIFICATION_NONE)
	put.call(Vector2(16, 17) * k, "YOUR UNITS", 11.0, C_LABEL, -1.0, true)
	var now := unit_picked()
	put.call(Vector2(100, 17) * k, said if said != "" else ("Click a card or a unit on the map to pick it." if now.is_empty() else "%s is picked." % name_of(now)), 12.0, C_PICKED if said != "" else C_WORDS)
	for e: Dictionary in cards():
		_card(e, is_same(e["u"], now), put)
	put.call(Vector2(16, 25.0 + CARD_H + 17.0) * k, "CALL IN", 11.0, C_LABEL, -1.0, true)
	put.call(Vector2(100, 25.0 + CARD_H + 17.0) * k, "Units and strikes cost points (pts), never tickets. Kills earn points. Each death costs a ticket: at 0 you have lost. Strikes can hit your own men: look at the circle.", 11.0, C_LABEL)
	for e: Dictionary in call_cards():
		var r: Rect2 = e["box"]
		var on: bool = e["why"] == ""
		var a := 1.0 if on else 0.45
		if e["strike"]:
			_panel.draw_rect(r, Color(0.18, 0.19, 0.16))
		else:
			_cloth(_panel, r, {"line": "fr"}.get(e["id"], e["id"]))
			_veil(r, 0.93, 0.55 if on else 0.80)
		_panel.draw_rect(r, C_PICKED if aiming != "" and e["id"] == aiming else Color(C_LABEL, 0.9 if on else 0.25), false, (3.0 if aiming == e["id"] else 1.5) * k)
		var wide := r.size.x - 16.0 * k
		put.call(r.position + Vector2(8, 15) * k, e["name"], 12.0, Color(C_WORDS, a), wide, true)
		put.call(r.position + Vector2(8, 29) * k, e["line"], 10.5, Color(C_LABEL, a), wide)
		var price := "free" if e["points"] == 0 else "%d pts%s" % [e["points"], " (guess)" if e["guess"] and on else ""]   # (gray cards: the line above the row says it)
		put.call(r.position + Vector2(8, 43) * k, price, 11.0, Color(C_POINTS, 1.0 if on else 0.6), wide, true)
		if not on:
			var w := font.get_string_size(e["why"], HORIZONTAL_ALIGNMENT_LEFT, -1, int(9.5 * k)).x
			put.call(Vector2(r.end.x - w - 7.0 * k, r.position.y + 43.0 * k), e["why"], 9.5, Color(C_LABEL, 0.8))
	put.call(Vector2(16.0 * k, _panel.size.y - 8.0 * k), "Right click: go there    Shift + right click: add a point    Alt + right click: stay exactly there    1 to 9: pick a unit    Wheel, drag: move the map    L: legend    Tab: close", 11.0, C_LABEL)


func _card(e: Dictionary, on: bool, put: Callable) -> void:
	var k := _k()
	var u: Dictionary = e["u"]
	var r: Rect2 = e["box"]
	var n := men_up(u).size()
	var a := 1.0 if n > 0 else 0.4
	_cloth(_panel, r, nation_of(u))
	_veil(r, 0.95, 0.45 if n > 0 else 0.85)
	var bad := half_lost(u)
	if bad and n > 0:
		_panel.draw_rect(r.grow(1.5 * k), Color(C_WARN, _flash()), false, 3.0 * k)
	else:
		_panel.draw_rect(r, C_LINE, false, 1.5 * k)
	if on:
		_panel.draw_rect(r.grow(4.0 * k if bad else 1.5 * k), C_PICKED, false, 3.0 * k)
	var x := 10.0
	if r.size.x > 170.0 * k:
		_head(r.position + Vector2(31, 33) * k, 22.0 * k, a)
		x = 62.0
	var wide := r.size.x - (x + 6.0) * k
	# (a second veil under the words, the right end of the flag is bright)
	_panel.draw_rect(Rect2(r.position + Vector2(x - 4.0, 3) * k, Vector2(wide + 6.0 * k, r.size.y - 6.0 * k)), Color(C_BACK, 0.45))
	put.call(r.position + Vector2(x, 16) * k, name_of(u), 13.0, Color(C_WORDS, a), wide, true)
	var men := "%d / %d" % [n, (u["men"] as Array).size()]
	put.call(Vector2(r.end.x - _bold.get_string_size(men, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13.0 * k)).x - 9.0 * k, r.position.y + 16.0 * k), men, 13.0, Color(C_WORDS, a), -1.0, true)
	put.call(r.position + Vector2(x, 33) * k, doing(u), 11.0, Color(C_PICKED, a), wide)
	put.call(r.position + Vector2(x, 48) * k, weapons(u), 11.0, Color(C_WORDS, 0.85), wide)
	if bad and n > 0:
		put.call(r.position + Vector2(x, 71) * k, "HALF THE MEN LOST" if n * 4 > (u["men"] as Array).size() else "NEARLY ALL LOST", 12.0, Color(C_WARN, _flash()), wide, true)


## A French soldier with his helmet, in a round frame.
func _head(c: Vector2, r: float, a: float) -> void:
	_panel.draw_circle(c, r, Color(0.23, 0.25, 0.20, a))
	var body := PackedVector2Array()   # (the shoulders, cut off by the frame)
	for i in 13:
		var w := lerpf(PI * 0.13, PI * 0.87, i / 12.0)
		body.append(c + Vector2(cos(w), sin(w)) * r * 0.97)
	body.append(c + Vector2(-0.35, 0.32) * r)
	body.append(c + Vector2(0.35, 0.32) * r)
	_panel.draw_colored_polygon(body, Color(0.38, 0.40, 0.27, a))
	_panel.draw_circle(c + Vector2(0, 0.05) * r, r * 0.36, Color(0.80, 0.62, 0.48, a))
	var dome := PackedVector2Array()
	for i in 13:
		var w := PI + PI * i / 12.0
		dome.append(c + Vector2(cos(w) * 0.46, sin(w) * 0.55 - 0.02) * r)
	_panel.draw_colored_polygon(dome, Color(0.28, 0.31, 0.20, a))
	_panel.draw_line(c + Vector2(-0.58, -0.02) * r, c + Vector2(0.58, -0.02) * r, Color(0.22, 0.24, 0.16, a), r * 0.12)
	for i: float in [-0.13, 0.13]:
		_panel.draw_circle(c + Vector2(i, 0.10) * r, r * 0.045, Color(C_DARK, a))
	_panel.draw_arc(c, r, 0.0, TAU, 40, Color(C_LABEL, a), 1.8 * _k(), true)
