extends Node
## Makes the two pictures of the README from a running battle. Needs a window:
##   godot --fixed-fps 60 res://tests/pictures.tscn
## The second picture is the same moment with every real enemy drawn on top as a white dot. That is only for the README; the player never sees it.

const Main := preload("res://main.tscn")
var map: CanvasLayer


func _ready() -> void:
	get_window().size = Vector2i(1600, 900)
	var s: Node = Main.instantiate()
	s.start_number = 5             # (the same battle every time)
	add_child(s)
	map = s.tactical
	map.steady = true
	await _wait(20.0)
	map.call_in("line")
	await _wait(5.0)
	map.paths.give(map.my_units()[-1], Vector3(8, 0, 30))
	await _wait(30.0)
	s.skirmish.begin_attack()
	await _wait(40.0)
	map.call_in("legion")
	await _wait(5.0)
	map.paths.give(map.my_units()[-1], Vector3(-25, 0, -10))
	await _wait(82.0)
	map.call_in("paras")
	var u: Dictionary = map.my_units()[-1]
	map.picked = u["id"]
	map.paths.give(u, Vector3(-52, 0, 28))
	map.paths.give(u, Vector3(0, 0, 25), false, true)
	map.paths.give(u, Vector3(38, 0, 5), false, true)
	var g: Array = map.sightings.groups(15.0).filter(func(e: Dictionary) -> bool: return e["seen"])
	g.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["at"].x > b["at"].x)
	map.call_in("mortar81")
	map.fire_at(map.to_screen(Vector2(g[0]["at"].x, g[0]["at"].z)))
	await _wait(12.0)
	map.look(Vector2(25, 5), 165.0)
	await _save("battle_map.png")
	var real := Control.new()
	real.position = Vector2(0, map.map_top())
	real.size = map._map.size
	real.clip_contents = true
	real.draw.connect(func() -> void:
		for m: Dictionary in s.fight.men:
			if m["side"] == "vm" and m["up"]:
				var p: Vector2 = map.to_screen(Vector2(m["node"].position.x, m["node"].position.z))
				real.draw_circle(p, 4.5, Color.BLACK)
				real.draw_circle(p, 3.2, Color.WHITE))
	map.add_child(real)
	s.fight.process_mode = Node.PROCESS_MODE_DISABLED
	await _save("battle_map_with_real_enemies.png")
	var known: int = s.fight.men.filter(func(m: Dictionary) -> bool: return m["side"] == "vm" and m["up"] and map.sightings._marks.has(m["node"].get_instance_id())).size()
	print("saved. Enemies on the hill: %d, seen now or in the last 21 seconds: %d" % [s.skirmish.men_up("vm"), known])
	get_tree().quit()


func _wait(seconds: float) -> void:
	map.is_open = false            # (it is not drawn while nobody looks; the waiting needs --fixed-fps)
	RenderingServer.render_loop_enabled = false
	for i in int(seconds * 60.0):
		await get_tree().physics_frame
	RenderingServer.render_loop_enabled = true
	map.is_open = true


func _save(file: String) -> void:
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://pictures/" + file)
