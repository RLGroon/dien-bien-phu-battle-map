extends Node3D
## MADE FOR THIS EXCERPT. Puts the pieces together: the hill, the stand-in battle, the rules, and the game's own battle map on top.
## In the full game this place is taken by the 3D scene with the real soldiers. The map asks for the same things here and there:
## fight, map, g, pieces, trench_map, craters.

const Hill := preload("res://stand_in/hill.gd")
const Battle := preload("res://stand_in/battle.gd")
const Skirmish := preload("res://stand_in/skirmish.gd")
const Strikes := preload("res://stand_in/strikes.gd")
const TacticalMap := preload("res://map/tactical_map.gd")

@export var start_number := 0      # 0: every battle is different. Any other number: the same luck every time

var fight: Node
var map: Node3D                    # holds the start places, the wire and the two named buildings
var g: RefCounted                  # the ground's heights
var pieces: Array
var trench_map: RefCounted
var craters: Array
var wave_clock := 0.0
var skirmish: Node
var strikes: Node
var tactical: CanvasLayer
var end_screen: Label


func _ready() -> void:
	var hill := Hill.new()
	hill.load_file()
	g = hill.ground
	pieces = hill.pieces
	trench_map = hill.trenches
	craters = hill.craters
	map = hill.scene
	add_child(map)
	end_screen = Label.new()
	end_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	end_screen.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_screen.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	end_screen.add_theme_font_size_override("font_size", 26)
	end_screen.text = "The map is closed and the battle goes on.\nTab opens the map again."
	add_child(end_screen)
	fight = Battle.new()
	add_child(fight)
	fight.setup(hill, start_number)
	skirmish = Skirmish.new()
	add_child(skirmish)
	skirmish.setup(self)
	strikes = Strikes.new()
	add_child(strikes)
	strikes.setup(skirmish)
	tactical = TacticalMap.new()
	add_child(tactical)
	tactical.setup(self)
	tactical.use_skirmish(skirmish)
	tactical.guns = strikes
	strikes.tactical = tactical
	skirmish.begin()
	skirmish.ended.connect(_show_end)
	tactical.toggle()
	tactical.said = "Place your units first. Press Space when you are ready for the attack."


func _show_end(score: Dictionary) -> void:
	end_screen.text = "THE %s WIN\n%s\n\nTickets left: French %d, Viet Minh %d\nKilled: French %d, Viet Minh %d\n\nR starts again" % [
		str(score["winner"]).to_upper(), score["why"], score["fr_left"], score["vm_left"], score["fr_dead"], score["vm_dead"]]


func _unhandled_key_input(ev: InputEvent) -> void:
	if not ev.is_pressed() or ev.is_echo():
		return
	if ev.keycode == KEY_SPACE and skirmish.begin_attack():
		tactical.said = "The attack has begun."
	elif ev.keycode == KEY_R and skirmish.rules.winner != "":
		get_tree().reload_current_scene()
