extends Node2D
## Screens: MENU (play, options, update), OPTIONS (word colours, rotation),
## CAMP (buy letters onto your rack, tap a rack letter then an empty square to
## place it, tap a letter and DELETE to throw it away, buy rows or columns,
## then FIGHT) and FIGHT (the two boards hit each other by themselves; tap
## when it's over). Every screen lays itself out for portrait or landscape.
## Dev flags (after --): --march (straight into a fight), --camp, --options,
## --board=CAT/A/T (rows, "." for empty; on hexes 0-5 and )!@#$% are bends), --rack=LETTERS --round=N --seed=N
## --speed=N --portrait --hex

const Update = preload("res://scripts/update.gd")

const BG := Color("#221c16")
const CELL := Color("#352d25")
const CELL_LINE := Color("#2a231d")
const PAPER := Color("#efe3c4")
const PAPER_DARK := Color("#8f8166")
const INK := Color("#17130f")
const PICK := Color("#e0a33c")
const THEIRS := Color("#d0604c")
const FROST := Color("#bfe0ea")
## A letter's tile, by what it does (Letters.KIND); the same colours name the
## effects in the word lists.
const KINDS := {
	"plain": Color("#d3cbb8"), "poison": Color("#93bf62"), "pierce": Color("#e59a5c"),
	"double": Color("#d9776c"), "freeze": Color("#93cfe0"), "shield": Color("#8c9fe0"),
	"heal": Color("#eea6c4"), "quick": Color("#b78fdc"),
}
const NECK := Color("#a2957c")  # a bend's band on the board
const BEND := Color("#4a4038")  # a bend tile, under its band
const SPARE := Color("#c4c2bb")  # a bend in the shop or on the rack
const ROTATIONS := ["AUTO", "PORTRAIT", "LANDSCAPE"]
const SETTINGS := "user://settings.cfg"
const HEX_ROW := 0.8660254  # hex rows sit this many hex-widths apart

var run: Run
var fight: Fight
var mode := "menu"  # menu, options, camp, fight, over
var sel_rack := -1
## No square: hex squares left of the middle have negative coordinates.
const NO_CELL := Vector2i(-99, -99)
var sel_cell := NO_CELL
var spell: Array[int] = []  # condensed: rack letters picked to spell with, in order
var menu_condensed := false  # the mode picked on the menu, while picking a shape
var speed := 1
var font: Font
var seed_value := -1
var buttons: Array = []  # [Rect2, action, arg], rebuilt every draw
var rotate_mode := "AUTO"
var box := StyleBoxFlat.new()
var hex_mode := false  # this run's board is hexes
var view_turn := 0  # your hex board, turned this many sixths round (any whole number)
var shown_turn := 0.0  # the angle it's drawn at, springing to view_turn
var turn_speed := 0.0
const TURN_PULL := 160.0  # the spring: how hard it pulls to the nearest sixth
const TURN_DAMP := 10.0  # and how fast its wobble dies down
var orient_words := true  # turn the board so a new or picked word reads left to right
var endless := true  # after a win, carry on against the same rivals
var show_words := false
var words_t := 0.0  # the word list sliding out, 0-1
var sel_word := ""  # the picked word's key
var show_players := false
var drag := {}  # a tile being held: {action, arg, size, from, at, moving}
var rack_rect := Rect2()
var board_box := Rect2()
var hex_tilt := 0.0  # while a board is part-way round, its tiles lean with it
var spell_rect := Rect2()  # condensed: the row being spelled in  # where your board is drawn in the shop: drag on it to spin it
var clock := 0.0
var orbits: Array = [[[], 0.0], [[], 0.0]]  # each side's clumps in a fight, as _orbits gives them
var cell_at: Array = [{}, {}]  # where each side's letters were last drawn in a fight
var list_open := true  # the fight's word list is out
var list_t := 1.0  # it sliding out, 0-1
var list_scroll := [0.0, 0.0]  # each side's part of the list
var list_rect := Rect2()
var list_parts: Array[Rect2] = [Rect2(), Rect2()]
const ORBIT_TILE := 34.0  # tile size in a fight, at most
const ORBIT_MIN := 15.0  # and at least: if it won't fit, the orbits close in instead
const ORBIT_GAP := 0.3  # tile widths between clumps
const SHIP_TURN := 40.0  # seconds for the biggest clump to turn once
const SPIN := 20.0  # the same, for the other clumps
const PAIR_TURN := 8.0  # two of a size circling each other
const ORBIT_SLOW := 15.0  # seconds round, for the nearest orbit
const ORBIT_FAST := 6.0  # and the furthest

# updates (phones): the latest release on GitHub, downloaded and handed to the installer
var http: HTTPRequest
var download: HTTPRequest
var update_state := ""
var update_tag := ""
var update_url := ""
var update_page := ""
var update_asked := false
var update_note := 0.0
var update_go := false  # tapped: fetch the newest release, then get it
var update_have := ""  # the release already downloaded, if any


func _ready() -> void:
	font = ThemeDB.fallback_font
	box.anti_aliasing = true
	get_tree().set_quit_on_go_back(false)
	_load_settings()
	var flags := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		flags[kv[0]] = kv[1] if kv.size() > 1 else ""
	if flags.has("seed"):
		seed_value = int(flags["seed"])
	if flags.has("portrait"):
		get_window().size = Vector2i(720, 1440)
	run = Run.new(seed_value, flags.has("hex"), flags.has("condensed"))
	if flags.has("round"):
		# Everyone plays the rounds before that one.
		for i in int(flags["round"]) - 1:
			run.result(true)
	if flags.has("auto"):
		# Your board as a rival would have built it by now.
		run.board = run.rivals[(run.foe + 1) % run.rivals.size()].board.copy()
	if flags.has("march") and not flags.has("board"):
		flags["board"] = "SWORD/O..../WAKE"
	if flags.has("board"):
		var lines := str(flags["board"]).to_upper().split("/")
		for y in lines.size():
			for x in lines[y].length():
				var l: String = lines[y][x]
				# Bends: 0-5 a wide one turned that far, and )!@#$% a sharp one.
				if l in "012345":
					l = "W" + l
				elif l in ")!@#$%":
					l = "S" + str(")!@#$%".find(l))
				if l == ".":
					continue
				if run.board.hex:
					# Hexes: the board's rows top to bottom, each left to right.
					var row := run.board.all_spaces().filter(func(q): return q.y == y - run.board.ring)
					row.sort()
					if x < row.size():
						run.board.place(row[x], l)
				else:
					run.board.place(Vector2i(x, y), l)
	if flags.has("rack"):
		for l in str(flags["rack"]).to_upper():
			run.rack.append(l)
	if flags.has("speed"):
		speed = int(flags["speed"])
	if FileAccess.file_exists(Update.APK):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Update.APK))
	if OS.get_name() == "Android":
		_check_update()
	for f in ["camp", "board", "rack", "round", "hex", "condensed"]:
		if flags.has(f):
			mode = "camp"
	if flags.has("options"):
		mode = "options"
	if flags.has("words"):
		show_words = true
	if flags.has("march") or flags.has("fight"):
		_start_fight()


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	rotate_mode = str(cfg.get_value("look", "rotation", "AUTO"))
	orient_words = bool(cfg.get_value("look", "orient", true))
	endless = bool(cfg.get_value("play", "endless", true))
	if not rotate_mode in ROTATIONS:
		rotate_mode = "AUTO"
	_apply_rotation()


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("look", "rotation", rotate_mode)
	cfg.set_value("look", "orient", orient_words)
	cfg.set_value("play", "endless", endless)
	cfg.save(SETTINGS)


func _apply_rotation() -> void:
	var o := {"AUTO": DisplayServer.SCREEN_SENSOR, "PORTRAIT": DisplayServer.SCREEN_SENSOR_PORTRAIT,
		"LANDSCAPE": DisplayServer.SCREEN_SENSOR_LANDSCAPE}
	DisplayServer.screen_set_orientation(o[rotate_mode])


func _notification(what: int) -> void:
	# The phone's back button: back to the menu, or out from the menu.
	# Back in the game after a while away: look again for the newest version.
	if what == NOTIFICATION_APPLICATION_RESUMED and OS.get_name() == "Android" and not update_state in ["checking", "downloading"]:
		_check_update()
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if mode == "menu":
			get_tree().quit()
		else:
			mode = "menu"


func _start_fight() -> void:
	spell.clear()
	sel_rack = -1
	sel_cell = NO_CELL
	fight = Fight.new(run.board, run.enemy, seed_value)
	orbits = [_orbits(fight.boards[0]), _orbits(fight.boards[1])]
	show_words = false
	list_open = true
	list_scroll = [0.0, 0.0]
	run.start_round()
	mode = "fight"


func _process(dt: float) -> void:
	update_note = maxf(0.0, update_note - dt)
	clock += dt
	if not (drag.get("spin", false) and drag["moving"]):
		var h := minf(dt, 0.05)
		turn_speed += ((view_turn * _step() - shown_turn) * TURN_PULL - turn_speed * TURN_DAMP) * h
		shown_turn += turn_speed * h
	words_t = move_toward(words_t, 1.0 if show_words else 0.0, dt * 6.0)
	list_t = move_toward(list_t, 1.0 if list_open else 0.0, dt * 5.0)
	if mode == "fight":
		for i in speed:
			fight.step(dt)
	queue_redraw()


## Taps act as before; in the shop, a tile can also be dragged: from the shop,
## the rack, or a square filled since the shop opened. Dragging anywhere else
## on a hex board spins it; let go and it springs to the nearest sixth.
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		if not drag.is_empty():
			var was: Vector2 = drag["at"]
			drag["at"] = e.position
			if not drag["moving"] and e.position.distance_to(drag["from"]) > 8.0:
				drag["moving"] = true
				if not drag.get("spin", false):
					sel_rack = -1
					sel_cell = NO_CELL
			if drag.has("list") and drag["moving"]:
				var dx: float = e.position.x - drag["from"].x
				var dy: float = e.position.y - drag["from"].y
				if drag["list"] and dx < -30.0 and absf(dx) > absf(dy):
					list_open = false
					drag = {}
				elif not drag["list"] and dx > 20.0:
					list_open = true
					drag = {}
				elif drag["list"]:
					list_scroll[drag["side"]] = drag["scroll"] - dy
				return
			if drag.get("spin", false) and drag["moving"]:
				var mid := board_box.get_center()
				shown_turn += wrapf((e.position - mid).angle() - (was - mid).angle(), -PI, PI)
				turn_speed = 0.0
		return
	if not (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT):
		return
	var p: Vector2 = e.position
	if not e.pressed:
		if drag.is_empty():
			return
		var d := drag
		drag = {}
		if d.has("list"):
			if not d["list"] and not d["moving"]:
				list_open = true
			return
		if d.get("spin", false) and d["moving"]:
			view_turn = roundi(shown_turn / _step())
		elif d["moving"]:
			_drop(d, _held_centre(d))
		elif d["action"] != "":
			_act(d["action"], d["arg"])
		else:
			sel_rack = -1
			sel_cell = NO_CELL
		return
	if show_players:
		show_players = false
		return
	if show_words:
		for b in buttons:
			if b[1] == "word" and (b[0] as Rect2).has_point(p):
				_act("word", b[2])
				return
		show_words = false
		return
	# The fight's word list: swiped away, back from the left edge, or scrolled.
	if mode == "fight" and fight.winner < 0:
		if list_t > 0.5 and list_rect.has_point(p):
			var side := 0 if list_parts[0].has_point(p) else 1
			drag = {"list": true, "from": p, "at": p, "moving": false, "side": side, "scroll": list_scroll[side]}
			return
		if list_t <= 0.0 and p.x < 28.0:
			drag = {"list": false, "from": p, "at": p, "moving": false}
			return
	var spin_ok := mode == "camp" and board_box.has_point(p)
	for b in buttons:
		if (b[0] as Rect2).has_point(p):
			if mode == "camp" and _can_drag(b[1], b[2]):
				drag = {"action": b[1], "arg": b[2], "size": (b[0] as Rect2).size.x, "from": p, "at": p, "moving": false}
			elif spin_ok and b[1] == "cell":
				drag = {"action": "cell", "arg": b[2], "from": p, "at": p, "moving": false, "spin": true}
			else:
				_act(b[1], b[2])
			return
	if spin_ok:
		drag = {"action": "", "arg": 0, "from": p, "at": p, "moving": false, "spin": true}
		return
	if mode == "fight" and fight.winner >= 0:
		_end_fight()
	elif mode == "camp":
		sel_rack = -1
		sel_cell = NO_CELL


func _act(what: String, arg: Variant) -> void:
	match what:
		"buy":
			run.buy(arg)
		"reroll":
			run.reroll(spell)
		"rack" when run.condensed:
			sel_cell = NO_CELL
			if run.entered != "":
				return
			if arg in spell:
				spell.erase(arg)
			else:
				spell.append(arg)
		"unspell":
			spell.remove_at(arg)
		"enter":
			if run.enter(spell):
				spell.clear()
		"rack":
			sel_cell = NO_CELL
			# Tapping a picked bend again turns it.
			if sel_rack == arg and run.turn_rack(arg):
				return
			sel_rack = -1 if sel_rack == arg else arg
		"cell":
			var c: Vector2i = arg
			if run.board.cells.has(c):
				sel_rack = -1
				if sel_cell == c and run.turn_bend(c):
					return
				sel_cell = NO_CELL if sel_cell == c else c
			elif run.condensed and run.entered != "":
				var before := _word_keys()
				if run.place_entered(c):
					_orient_new(before)
			elif sel_rack >= 0:
				var before := _word_keys()
				if run.place(sel_rack, c):
					sel_rack = -1
					_orient_new(before)
			elif sel_cell != NO_CELL:
				var before := _word_keys()
				if run.move(sel_cell, c):
					sel_cell = NO_CELL
					_orient_new(before)
		"take_back":
			run.take_back(sel_cell)
			sel_cell = NO_CELL
		"delete":
			if sel_cell != NO_CELL:
				run.delete(sel_cell)
			elif sel_rack >= 0:
				run.delete_rack(sel_rack)
			sel_rack = -1
			sel_cell = NO_CELL
		"grow":
			if run.grow():
				sel_cell = NO_CELL
		"fight":
			_start_fight()
		"speed":
			speed = {1: 2, 2: 4, 4: 1}[speed]
		"again":
			run = Run.new(seed_value, run.board.hex, run.condensed)
			spell.clear()
			run.endless = endless
			mode = "camp"
		"keep_going":
			run.keep_going()
			mode = "camp"
		"endless":
			endless = arg
			run.endless = endless
			_save_settings()
		"mode":
			menu_condensed = arg
			mode = "shape"
		"play":
			var hex: bool = arg
			if run.over() or run.board.hex != hex or run.condensed != menu_condensed:
				run = Run.new(seed_value, hex, menu_condensed)
				spell.clear()
				run.endless = endless
				fight = null
				view_turn = 0
			mode = "fight" if fight != null else "camp"
		"menu":
			mode = "menu"
		"options":
			mode = "options"
		"players":
			show_players = true
		"words":
			show_words = true
			sel_word = ""
		"turn":
			view_turn += 1
		"word":
			sel_word = arg
			if orient_words:
				_orient(arg)
		"orient":
			orient_words = arg
			_save_settings()
		"rotate":
			rotate_mode = arg
			_apply_rotation()
			_save_settings()
		"update":
			update_tap()


func _can_drag(action: String, arg: Variant) -> bool:
	match action:
		"buy":
			return run.shop[arg] != "" and run.gold >= Letters.price(run.shop[arg])
		"rack":
			return not run.condensed or (not arg in spell and run.entered == "")
		"unspell", "entered":
			return true
		"cell":
			return run.fresh.has(arg)
	return false


## Where a held tile is: lifted above the finger.
func _held_centre(d: Dictionary) -> Vector2:
	return d["at"] - Vector2(0, d["size"] * 0.6)


## A tile is being held (not the board being spun).
func _holding() -> bool:
	return drag.get("moving", false) and not drag.get("spin", false)


func _held_is(action: String, arg: Variant) -> bool:
	return _holding() and drag["action"] == action and drag["arg"] == arg


## Lets go of a held tile at c: onto an empty square, or onto the rack.
func _drop(d: Dictionary, c: Vector2) -> void:
	var target := NO_CELL
	for b in buttons:
		if b[1] == "cell" and (b[0] as Rect2).has_point(c):
			target = b[2]
	var to_rack := rack_rect.has_point(c)
	var before := _word_keys()
	match d["action"]:
		"rack" when run.condensed:
			if spell_rect.has_point(c) and not d["arg"] in spell:
				spell.append(d["arg"])
		"unspell":
			if not spell_rect.has_point(c):
				spell.remove_at(d["arg"])
		"entered":
			if target != NO_CELL:
				run.place_entered(target)
			elif to_rack:
				run.unenter()
		"buy":
			if target != NO_CELL:
				run.buy_to(d["arg"], target)
			elif to_rack:
				run.buy(d["arg"])
		"rack":
			if target != NO_CELL:
				run.place(d["arg"], target)
		"cell":
			if target != NO_CELL:
				run.move(d["arg"], target)
			elif to_rack:
				run.take_back(d["arg"])
	_orient_new(before)


## The held tile, lifted: a shadow under it, and a slight wobble.
func _held() -> void:
	if not _holding():
		return
	var arg: Variant = drag["arg"]
	var l: String
	var word := ""
	match drag["action"]:
		"buy":
			l = run.shop[arg]
		"rack":
			l = run.rack[arg]
		"unspell":
			l = run.rack[spell[arg]]
		"entered":
			l = run.entered[0]
			word = run.entered
		_:
			l = run.board.cells[arg]
			word = run.board.source.get(arg, "")
	var s: float = drag["size"] * 1.15
	var c := _held_centre(drag)
	_shape(Rect2(c - Vector2(s, s) * 0.5 + Vector2(3, 7), Vector2(s, s)), Color(INK, 0.45))
	draw_set_transform(c, sin(clock * 14.0) * 0.06)
	_tile(Rect2(-s * 0.5, -s * 0.5, s, s), l, Color.TRANSPARENT, false, word)
	draw_set_transform(Vector2.ZERO)


func _word_keys() -> Dictionary:
	var out := {}
	for w in run.board.words():
		out[Fight.key_of(w)] = true
	return out


## If placing made a new word, turns the board so the longest new one reads
## left to right (when that's switched on).
func _orient_new(before: Dictionary) -> void:
	var best := ""
	var most := 0
	for w in run.board.words():
		var k := Fight.key_of(w)
		if not before.has(k) and w["cells"].size() > most:
			best = k
			most = w["cells"].size()
	if best != "" and orient_words:
		_orient(best)


## Turns the board the fewest steps that make a word read left to right.
func _orient(key: String) -> void:
	var dirs := run.board.dirs()
	var n := dirs.size()
	for w in run.board.words():
		if Fight.key_of(w) != key:
			continue
		var d := dirs.find(w["path"][1] - w["path"][0])
		var k := posmod(-d - view_turn, n)
		view_turn += k - n if k > n / 2 else k


## One turn: a sixth on hexes, a quarter on squares.
static func _turn_step(b: Board) -> float:
	return PI / 3.0 if b.hex else PI / 2.0


func _step() -> float:
	return _turn_step(run.board)


## The angle your board will settle at.
func _my_turn() -> float:
	return view_turn * _step()


## Under the board: the word list, and on hexes the button that turns it.
func _board_buttons(r: Rect2) -> void:
	_button(Rect2(r.position, Vector2(76, r.size.y)), "WORDS", "words")
	_button(Rect2(r.end.x - 76, r.position.y, 76, r.size.y), "TURN", "turn")


## +SIDE: the board's next piece, clockwise.
func _grow_buttons(r: Rect2) -> void:
	var g := run.grow_cost()
	_button(Rect2(r.position, Vector2(r.size.x * 0.5, r.size.y)), "+SIDE %d" % g, "grow", 0, run.gold >= g and run.board.can_grow())


## The words on your board and what each does, sliding out over r from the
## side `from` points to. Tap one to light it up on the board.
func _words_panel(S: Vector2, r: Rect2, from: Vector2) -> void:
	if words_t <= 0.0:
		return
	var k := 1.0 - pow(1.0 - words_t, 3.0)
	r.position += from * r.size * (1.0 - k)
	draw_rect(r, Color("#2b241d"))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 2)), PICK)
	var list := Fight.list(run.board).filter(func(e): return e.has("text"))
	list.sort_custom(func(x, y): return x["dmg"] > y["dmg"])
	var y := r.position.y + 10.0
	if list.is_empty():
		_text("NO WORDS YET", Vector2(r.position.x + 12, y + 16), 13, PAPER_DARK)
	for e in list:
		var does := []  # [what it says, the kind it's coloured as]
		for kind in ["pierce", "poison", "freeze", "shield", "heal"]:
			if e[kind] > 0.0:
				does.append(["%.1f %s" % [e[kind], kind.to_upper()], kind])
		var high := 26.0 if does.is_empty() else 42.0
		if y + high + 2 > r.end.y:
			break
		var row := Rect2(r.position.x + 8, y, r.size.x - 16, high)
		_round(row, CELL)
		if e["key"] == sel_word:
			_round(row, PICK, false, 2)
		_text(e["text"], Vector2(row.position.x + 8, row.position.y + 18), 13)
		_text("%.1f DMG / %.1fS" % [e["dmg"], e["every"]], Vector2(row.position.x, row.position.y + 18), 11, PAPER_DARK, HORIZONTAL_ALIGNMENT_RIGHT, row.size.x - 8)
		var fx := row.position.x + 8
		for what in does:
			_text(what[0], Vector2(fx, row.position.y + 34), 11, KINDS[what[1]])
			fx += font.get_string_size(what[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 10
		buttons.append([row, "word", e["key"]])
		y += high + 4.0


func _end_fight() -> void:
	run.result(fight.winner == 0)
	fight = null
	mode = "over" if run.over() else "camp"


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	buttons.clear()
	hex_mode = run.board.hex and not mode in ["menu", "options", "shape"]
	var S := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, S), BG)
	match mode:
		"menu":
			_menu(S)
		"shape":
			_shape_menu(S)
		"options":
			_options(S)
		"camp":
			_camp(S)
			_held()
		"fight":
			_fight(S)
		"over":
			_over(S)


func _text(s: String, pos: Vector2, size: int, col := PAPER, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(font, pos, s, align, width, size, col)


## A rounded rectangle, filled or as an outline.
func _round(r: Rect2, col: Color, filled := true, width := 2) -> void:
	box.bg_color = col
	box.draw_center = filled
	box.border_color = col
	box.set_border_width_all(0 if filled else width)
	box.set_corner_radius_all(int(minf(r.size.x, r.size.y) * 0.16))
	draw_style_box(box, r)


func _button(r: Rect2, label: String, action: String, arg: Variant = 0, on := true, fill := PAPER) -> void:
	_round(r, fill if on else PAPER_DARK)
	_text(label, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 5), 13, INK if on else Color(INK, 0.5), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	buttons.append([r, action, arg])


## A tile's shape: a rounded square, or on a hex board a rounded hexagon,
## point up, as wide as r.
func _shape(r: Rect2, col: Color, filled := true, width := 2) -> void:
	if not hex_mode:
		if hex_tilt == 0.0:
			_round(r, col, filled, width)
			return
		draw_set_transform(r.get_center(), hex_tilt)
		_round(Rect2(-r.size * 0.5, r.size), col, filled, width)
		draw_set_transform(Vector2.ZERO)
		return
	var pts := _hex_points(r.get_center(), r.size.x / sqrt(3.0), r.size.x * 0.1)
	if filled:
		draw_colored_polygon(pts, col)
	else:
		pts.append(pts[0])
		draw_polyline(pts, col, width, true)


## A hexagon's outline, point up (leaning by hex_tilt), its corners rounded by bend.
func _hex_points(c: Vector2, rad: float, bend: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var inward := bend / cos(PI / 6.0)
	for k in 6:
		var a := -PI * 0.5 + k * PI / 3.0 + hex_tilt
		var ctr := c + Vector2(cos(a), sin(a)) * (rad - inward)
		for i in 5:
			var t := a - PI / 6.0 + PI / 3.0 * i / 4.0
			pts.append(ctr + Vector2(cos(t), sin(t)) * bend)
	return pts


## Condensed: the word a letter was spelled from goes small along the bottom.
## A letter tile, in the colour of what it does unless told otherwise, with its price in the corner if asked (the classic shop). A
## bend: a band from one of its sides to the other, in fill.
func _tile(r: Rect2, l: String, fill := Color.TRANSPARENT, corner := false, word := "") -> void:
	if fill == Color.TRANSPARENT:
		fill = SPARE if Board.is_bend(l) else KINDS[Letters.KIND[l]]
	if Board.is_bend(l):
		_shape(r, BEND)
		var c := r.get_center()
		var s := Board.bend_sides(l)
		var w := r.size.x * 0.3
		var ends: Array[Vector2] = []
		for side in [s.x, s.y]:
			ends.append(c + Vector2.from_angle(side * PI / 3.0 + hex_tilt) * r.size.x * 0.5)
		for e in ends:
			draw_line(c, e, fill, w, true)
		draw_circle(c, w * 0.5, fill, true, -1.0, true)
		return
	_shape(r, fill)
	var size := int(r.size.x * 0.62)
	var c := r.get_center()
	var up := 0.0
	if word != "":
		# As big as fits across, up to a quarter of the tile.
		var wide := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x / 100.0
		var ws := int(minf(r.size.x * 0.25, r.size.x * 0.88 / wide))
		if ws >= 3:
			size = int(r.size.x * 0.54)
			up = r.size.x * 0.1
			_text(word, Vector2(r.position.x, c.y + r.size.x * 0.36), ws, Color(INK, 0.8), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	_text(l, Vector2(r.position.x, c.y + size * 0.36 - up), size, INK, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if corner and r.size.x >= 20.0:
		var cs := maxi(7, int(r.size.x * 0.24))
		var at := Vector2(c.x + r.size.x * 0.3 - cs, c.y + r.size.x * 0.38) if hex_mode else Vector2(r.end.x - cs - 2, r.end.y - 3)
		_text("%d" % Letters.TIER[l], at, cs, INK, HORIZONTAL_ALIGNMENT_RIGHT, cs)


## Each board letter's colour: what it does, darker if it's in no word (a
## letter spelled from a word always strikes as that word).
func _colours(b: Board) -> Dictionary:
	var best := Board.longest(b.words())
	var out := {}
	for p in b.cells:
		var col: Color = NECK if Board.is_bend(b.cells[p]) else KINDS[Letters.KIND[b.cells[p]]]
		out[p] = col if best.has(p) or b.source.has(p) else col.darkened(0.45)
	return out


## Where each square sits on screen, squares (or hexes) c across, relative
## to the board's top-left, and the board's size. A hex board can be turned:
## angle, in radians.
func _layout(b: Board, c: float, angle := 0.0) -> Dictionary:
	var pos := {}
	# Sized as it will be once it stops turning; turning round its middle.
	var snapped := snappedf(angle, _turn_step(b))
	var lo := Vector2(INF, INF)
	var hi := -lo
	for p in b.all_spaces():
		var at := Vector2(p.x + p.y * 0.5, p.y * HEX_ROW) if b.hex else Vector2(p) + Vector2(0.5, 0.5)
		var v := at.rotated(snapped) * c
		pos[p] = v
		lo = lo.min(v)
		hi = hi.max(v)
	var m := Vector2(0.5, 1.0 / sqrt(3.0)) * c if b.hex else Vector2(0.5, 0.5) * c
	var size := hi - lo + m * 2.0
	for p in pos:
		pos[p] = (pos[p] - lo + m - size * 0.5).rotated(angle - snapped) + size * 0.5
	return {"pos": pos, "size": size}


func _extent(b: Board, c: float, angle := 0.0) -> Vector2:
	return _layout(b, c, angle)["size"]


## The middle of square p on a board with its top-left at o.
func _centre(b: Board, o: Vector2, c: float, p: Vector2i, angle := 0.0) -> Vector2:
	return o + _layout(b, c, angle)["pos"][p]


## The biggest square size, up to most, that fits a board in w by h.
func _fit(b: Board, w: float, h: float, most: float, angle := 0.0) -> float:
	var e := _extent(b, 1.0, angle)
	return floorf(minf(most, minf(w / e.x, h / e.y)))


## A board with its top-left at o, squares c across. In a fight, side: which
## board it is (for its struck and frozen letters). Neighbouring letters of a
## word are joined, in the word's colour; on hexes, with an arrow the way it reads.
func _board(b: Board, o: Vector2, c: float, action := "", side := -1, angle := 0.0) -> void:
	# While a tile is held, it's off the board, and the square under it lights up.
	var dropping: bool = action == "cell" and _holding()
	if dropping and drag["action"] == "cell":
		b = b.copy()
		b.cells.erase(drag["arg"])
	var lay := _layout(b, c, angle)
	if action == "cell":
		board_box = Rect2(o, lay["size"])
	# The tiles turn with the board; the letters on them stay upright.
	hex_tilt = angle - snappedf(angle, _turn_step(b))
	if not b.hex:
		var mid: Vector2 = o + lay["size"] * 0.5
		var half: Vector2 = lay["size"] * 0.5 + Vector2(2, 2)
		var frame := PackedVector2Array()
		for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			frame.append(mid + (half * corner).rotated(hex_tilt))
		draw_colored_polygon(frame, CELL_LINE)
	var cols := _colours(b)
	var inset := maxf(1.5, c * 0.07)
	var tiles := {}
	for p in b.all_spaces():
		var ctr: Vector2 = o + lay["pos"][p]
		var r := Rect2(ctr - Vector2(c, c) * 0.5 + Vector2(1, 1), Vector2(c - 2, c - 2))
		var hit := r
		if b.hex:
			_shape(r, CELL)
			hit = Rect2(ctr - Vector2(c, c * HEX_ROW) * 0.5, Vector2(c, c * HEX_ROW))
		else:
			draw_set_transform(ctr, hex_tilt)
			draw_rect(Rect2(r.position - ctr, r.size), CELL)
			draw_set_transform(Vector2.ZERO)
		if action != "":
			buttons.append([hit, action, p])
		if not b.cells.has(p):
			if dropping and hit.has_point(_held_centre(drag)):
				_shape(r.grow(-inset), PICK, false, 2)
			continue
		tiles[p] = r.grow(-inset)
		if side >= 0 and fight.fired[side].get(p, 99.0) < 0.25:
			_shape(r, PICK)
	var ws := b.words()
	for i in ws.size():
		var way: Array = ws[i]["path"]
		var col: Color = KINDS[Letters.main_kind(ws[i]["text"])]
		for k in way.size() - 1:
			_join(tiles[way[k]], tiles[way[k + 1]], col, true)
			if Board.is_bend(b.cells[way[k + 1]]):
				cols[way[k + 1]] = col
	var lit := {}  # the word picked in the word list
	if action == "cell" and show_words:
		for w in ws:
			if Fight.key_of(w) == sel_word:
				for q in w["cells"]:
					lit[q] = true
	for p in tiles:
		var t: Rect2 = tiles[p]
		if lit.has(p):
			_shape(t.grow(2.0 + sin(clock * 8.0)), PICK)
		_tile(t, b.cells[p], cols[p], false, b.source.get(p, ""))
		if side >= 0 and fight.is_frozen(side, p):
			_shape(t, Color(FROST, 0.45))
		if p == sel_cell:
			_shape(t.grow(1), PICK, false, 3)
	hex_tilt = 0.0


## Joins two neighbouring tiles: a neck between them that curves out into
## each tile's edge, and an arrow on it the way the word reads, if asked.
func _join(ta: Rect2, tb: Rect2, col: Color, arrow := false) -> void:
	var a := ta.get_center()
	var b := tb.get_center()
	var d := (b - a).normalized()
	var n := Vector2(-d.y, d.x)
	var half := ta.size.x * 0.5
	var gap := (b - a).length() - ta.size.x
	var h := ta.size.x * (0.3 if hex_mode else 0.34)
	var ea := a + d * half
	var eb := b - d * half
	draw_colored_polygon(PackedVector2Array([ea - d + n * h * 0.5, eb + d + n * h * 0.5, eb + d - n * h * 0.5, ea - d - n * h * 0.5]), col)
	var f := minf(gap * 0.5, ta.size.x * 0.14)
	for s in [-1.0, 1.0]:
		_fillet(ea + n * s * h * 0.5, n * s, d, f, col)
		_fillet(eb + n * s * h * 0.5, n * s, -d, f, col)
	if arrow:
		var m := (ea + eb) * 0.5
		var k := h * 0.4
		draw_colored_polygon(PackedVector2Array([m + d * k * 1.2, m - d * k + n * k * 0.6, m - d * k - n * k * 0.6]), col.darkened(0.45))


## The curved corner where the neck meets a tile: P is where they meet, u runs
## along the tile's edge away from the neck, v along the neck.
func _fillet(p: Vector2, u: Vector2, v: Vector2, f: float, col: Color) -> void:
	var c := p + (u + v) * f
	var pts := PackedVector2Array([p])
	for i in 9:
		var t := PI * 0.5 * i / 8.0
		pts.append(c - v * f * cos(t) - u * f * sin(t))
	draw_colored_polygon(pts, col)


func _menu(S: Vector2) -> void:
	var title := "WORDCLASH"
	var c := floorf(minf(40.0, (S.x - 24.0) / title.length()))
	var x0 := (S.x - c * title.length()) * 0.5
	var y0 := floorf(S.y * 0.3 - c)
	for i in title.length():
		_tile(Rect2(x0 + i * c + 1, y0, c - 2, c - 2), title[i])
	var w := 200.0
	var x := (S.x - w) * 0.5
	var y := y0 + c + 30.0
	_button(Rect2(x, y, w, 40), "CLASSIC", "mode", false, true, PICK)
	_button(Rect2(x, y + 48, w, 40), "CONDENSED", "mode", true, true, PICK)
	_button(Rect2(x, y + 98, w, 34), "OPTIONS", "options")
	_button(Rect2(x, y + 142, w, 34), update_label(), "update")
	_text("v" + str(ProjectSettings.get_setting("application/config/version")), Vector2(0, S.y - 10), 11, PAPER_DARK, HORIZONTAL_ALIGNMENT_CENTER, S.x)


## After the mode, the shape.
func _shape_menu(S: Vector2) -> void:
	var w := 200.0
	var x := (S.x - w) * 0.5
	var y := floorf(S.y * 0.3)
	_text("CONDENSED" if menu_condensed else "CLASSIC", Vector2(0, y - 16), 18, PAPER, HORIZONTAL_ALIGNMENT_CENTER, S.x)
	_button(Rect2(x, y, w, 40), "SQUARES", "play", false, true, PICK)
	_button(Rect2(x, y + 48, w, 40), "HEXES", "play", true, true, PICK)
	_button(Rect2(x, y + 98, w, 34), "BACK", "menu")


func _options(S: Vector2) -> void:
	var x := 16.0
	var y := 34.0
	_text("ROTATION", Vector2(x, y), 15)
	for i in ROTATIONS.size():
		var r := Rect2(x + i * 98, y + 10, 92, 32)
		_button(r, ROTATIONS[i], "rotate", ROTATIONS[i], true, PICK if rotate_mode == ROTATIONS[i] else PAPER)
	y += 70.0
	_text("TURN WORDS TO READ ACROSS", Vector2(x, y), 15)
	_button(Rect2(x, y + 10, 92, 32), "ON", "orient", true, true, PICK if orient_words else PAPER)
	_button(Rect2(x + 98, y + 10, 92, 32), "OFF", "orient", false, true, PAPER if orient_words else PICK)
	y += 70.0
	_text("ENDLESS AFTER A WIN", Vector2(x, y), 15)
	_button(Rect2(x, y + 10, 92, 32), "ON", "endless", true, true, PICK if endless else PAPER)
	_button(Rect2(x + 98, y + 10, 92, 32), "OFF", "endless", false, true, PAPER if endless else PICK)
	_button(Rect2(S.x - 116, S.y - 50, 100, 36), "BACK", "menu")


func _camp(S: Vector2) -> void:
	_text("ROUND %d" % run.round_no, Vector2(10, 18), 15)
	_text("GOLD %d" % run.gold, Vector2(100, 18), 15, PICK)
	_text("LIVES %d" % run.lives, Vector2(180, 18), 15)
	_button(Rect2(S.x - 70, 4, 62, 22), "MENU", "menu")
	# FIGHT up top, away from the rack, so it isn't hit by accident.
	if S.x > S.y:
		_button(Rect2(S.x - 182, 4, 104, 22), "FIGHT", "fight", 0, true, PICK)
	var b := run.board
	var g := run.grow_cost()
	var full := run.rack.size() >= run.rack_size()
	var selected := sel_rack >= 0 or sel_cell != NO_CELL
	if S.x > S.y:
		# Landscape: the board on the left, the shop on the right, the rack along the bottom.
		var sx := maxf(320.0, S.x - 326.0)
		var c := _fit(b, sx - 30.0, S.y - 128.0, 46.0, _my_turn())
		_board(b, Vector2(12, 32), c, "cell", -1, shown_turn)
		_board_buttons(Rect2(12, S.y - 86, 160, 28))
		if run.condensed:
			_spell_row(Vector2(sx, 32), 42.0, Rect2(S.x - 70, 32, 62, 38))
		else:
			_shop(Vector2(sx, 32), 38.0, 42.0, Rect2(sx + Run.SHOP_SIZE * 42, 32, 62, 38), full)
		if run.condensed:
			_reroll_button(Rect2(sx, 78, 103, 26))
		else:
			_grow_buttons(Rect2(sx, 78, 206, 26))
		_standings(Vector2(sx, 116), minf(314.0, S.x - sx - 8), floorf(minf(22.0, (S.y - 176.0) / (Run.RIVALS + 1))))
		var ry := S.y - 46
		_rack(Vector2(12, ry), 36.0, 40.0)
		if selected:
			_button(Rect2(run.rack_size() * 40 + 24, ry, 76, 36), "DELETE", "delete", 0, true, THEIRS)
		_words_panel(S, Rect2(S.x * 0.5, 0, S.x * 0.5, S.y), Vector2(1, 0))
		return
	# Portrait: FIGHT up top, the board, then the shop and the rack at the bottom.
	var ry := S.y - 54
	var gy := ry - 40
	var sy := gy - 52
	_text("NEXT: " + run.rivals[run.foe].name, Vector2(10, 46), 13, THEIRS)
	_button(Rect2(S.x - 184, 30, 84, 26), "PLAYERS", "players")
	_button(Rect2(S.x - 92, 30, 84, 26), "FIGHT", "fight", 0, true, PICK)
	var top := 62.0
	var bottom := sy - 44.0
	var c := _fit(b, S.x - 20.0, bottom - top, 48.0, _my_turn())
	var e := _extent(b, c, _my_turn())
	var o := Vector2(floorf((S.x - e.x) * 0.5), floorf(top + (bottom - top - e.y) * 0.5))
	_board(b, o, c, "cell", -1, shown_turn)
	_board_buttons(Rect2(8, sy - 38, S.x - 16, 28))
	if run.condensed:
		_spell_row(Vector2(8, sy), 44.0, Rect2(S.x - 80, sy, 72, 40))
	else:
		_shop(Vector2(8, sy), 40.0, 44.0, Rect2(8 + Run.SHOP_SIZE * 44, sy, S.x - 16 - Run.SHOP_SIZE * 44, 40), full)
	if run.condensed:
		_reroll_button(Rect2(8, gy, 114, 30))
	else:
		_grow_buttons(Rect2(8, gy, 228, 30))
	if selected:
		_button(Rect2(S.x - 112, gy, 104, 30), "DELETE", "delete", 0, true, THEIRS)
	var rs := minf(44.0, floorf((S.x - 16.0) / run.rack_size()))
	_rack(Vector2(floorf((S.x - run.rack_size() * rs) * 0.5) + 2, ry), rs - 4.0, rs)
	_words_panel(S, Rect2(0, sy - 40, S.x, S.y - sy + 40), Vector2(0, 1))
	if show_players:
		draw_rect(Rect2(Vector2.ZERO, S), Color(INK, 0.85))
		_standings(Vector2(16, 60), S.x - 32, 30.0)


## Everyone in the run and their lives, most lives first; who you fight next
## in red, those knocked out greyed.
func _standings(o: Vector2, w: float, h: float) -> void:
	var rows := [["YOU", run.lives, -1]]
	for i in run.rivals.size():
		rows.append([run.rivals[i].name, run.rivals[i].lives, i])
	rows.sort_custom(func(a, b): return a[1] > b[1])
	var size := int(h * 0.55)
	for k in rows.size():
		var r := Rect2(o.x, o.y + k * h, w, h - 2)
		var out: bool = rows[k][1] <= 0
		var col := PAPER_DARK if out else (THEIRS if rows[k][2] == run.foe else (PICK if rows[k][2] == -1 else PAPER))
		_round(r, CELL)
		_text(rows[k][0], Vector2(r.position.x + 8, r.position.y + h * 0.5 + size * 0.35), size, col)
		_text("OUT" if out else str(rows[k][1]), Vector2(r.position.x, r.position.y + h * 0.5 + size * 0.35), size, col, HORIZONTAL_ALIGNMENT_RIGHT, w - 8)


## The shop's letters from o, price in the corner, and REROLL in rr.
func _shop(o: Vector2, size: float, step: float, rr: Rect2, full: bool) -> void:
	for i in run.shop.size():
		var r := Rect2(o.x + i * step, o.y, size, size)
		var l := run.shop[i]
		if l == "" or _held_is("buy", i):
			_round(r, CELL)
			continue
		_tile(r, l, Color.TRANSPARENT, true)
		if run.gold < Letters.price(l) or full:
			_round(r, Color(BG, 0.55))
		buttons.append([r, "buy", i])
	_button(rr, "REROLL %d" % Run.REROLL, "reroll", 0, run.gold >= Run.REROLL)


## Condensed: the word being spelled, from o, lit when it's a word, and ENTER
## in rr. Once entered it's one tile, to drag or tap onto the board.
func _spell() -> String:
	var w := ""
	for i in spell:
		w += run.rack[i]
	return w


func _spelled() -> String:
	var w := _spell()
	return w if Letters.is_word(w) else ""


func _spell_row(o: Vector2, step: float, rr: Rect2) -> void:
	step = minf(step, (rr.position.x - o.x) / run.rack_size())
	var size := step - 4.0
	var box := Rect2(o - Vector2(4, 4), Vector2(run.rack_size() * step + 4, size + 8))
	spell_rect = box
	_round(box, CELL)
	if run.entered != "":
		_round(box, PICK, false, 2)
		var r := Rect2(o, Vector2(size, size))
		if not _held_is("entered", 0):
			_tile(r, run.entered[0])
		_text(run.entered, Vector2(o.x + step + 4, o.y + size * 0.5 + 6), 16)
		buttons.append([r, "entered", 0])
	else:
		var dropping: bool = _holding() and drag["action"] == "rack" and box.has_point(_held_centre(drag))
		if _spelled() != "" or dropping:
			_round(box, PICK, false, 2)
		for k in spell.size():
			var r := Rect2(o.x + k * step, o.y, size, size)
			if not _held_is("unspell", k):
				_tile(r, run.rack[spell[k]])
			buttons.append([r, "unspell", k])
	_button(rr, "ENTER", "enter", 0, run.entered == "" and _spelled() != "", PICK)


func _reroll_button(r: Rect2) -> void:
	var cost := run.reroll_cost()
	_button(r, "REROLL" if cost == 0 else "REROLL %d" % cost, "reroll", 0, run.gold >= cost)


func _rack(o: Vector2, size: float, step: float) -> void:
	var r_box := Rect2(o - Vector2(4, 4), Vector2(run.rack_size() * step - step + size + 8, size + 8))
	rack_rect = r_box
	_round(r_box, Color("#5e4a35"))
	if _holding() and drag["action"] != "rack" and r_box.has_point(_held_centre(drag)):
		_round(r_box, PICK, false, 2)
	# A letter placed since the shop opened goes back with a tap on the rack.
	if run.fresh.has(sel_cell) and run.rack.size() < run.rack_size():
		_round(r_box, PICK, false, 2)
		buttons.append([r_box, "take_back", 0])
	for i in run.rack.size():
		var r := Rect2(o.x + i * step, o.y, size, size)
		if i in spell:
			buttons.append([r, "rack", i])
			continue
		if _held_is("rack", i):
			buttons.append([r, "rack", i])
			continue
		_tile(r, run.rack[i])
		if i == sel_rack:
			_round(r.grow(1), PICK, false, 3)
		buttons.append([r, "rack", i])


## A board's health, filling from the left (or from the right), its shield underneath.
func _health(s: int, r: Rect2, from_right: bool) -> void:
	var f: float = maxf(0.0, fight.core[s] / Fight.CORE)
	draw_rect(r, CELL)
	var col := PAPER if s == 0 else THEIRS
	if fight.core_hurt[s] < 0.12:
		col = PICK
	draw_rect(Rect2(r.position.x + (r.size.x * (1.0 - f) if from_right else 0.0), r.position.y, r.size.x * f, r.size.y), col)
	# The end of it that poison is about to take.
	var v := minf(f, fight.poison_left(s) / Fight.CORE)
	if v > 0.0:
		draw_rect(Rect2(r.position.x + r.size.x * ((1.0 - f) if from_right else (f - v)), r.position.y, r.size.x * v, r.size.y), KINDS["poison"])
	var g: float = fight.shield[s] / Fight.SHIELD_MAX
	if g > 0.0:
		draw_rect(Rect2(r.position.x + (r.size.x * (1.0 - g) if from_right else 0.0), r.end.y + 2, r.size.x * g, 4), KINDS["shield"])


func _fight(S: Vector2) -> void:
	# The word list slides in from the left, and the two sides move over for it.
	var k := 1.0 - pow(1.0 - list_t, 3.0)
	var lw := 180.0 if S.x > S.y else 116.0
	var off := lw * k
	var halves: Array[Rect2] = []
	var bars: Array[Rect2] = []
	if S.x > S.y:
		# Landscape: you on the left, them on the right, a line between.
		var mid := off + (S.x - off) * 0.5
		var top := 56.0
		halves = [Rect2(off + 8, top, mid - off - 16, S.y - top - 8), Rect2(mid + 8, top, S.x - mid - 16, S.y - top - 8)]
		draw_line(Vector2(mid, top - 4), Vector2(mid, S.y - 6), CELL, 2.0)
		var bw := minf(150.0, mid - off - 24)
		bars = [Rect2(mid - 16 - bw, 34, bw, 12), Rect2(mid + 16, 34, bw, 12)]
		_health(0, bars[0], true)
		_health(1, bars[1], false)
		_text("YOU", Vector2(bars[0].position.x, 30), 11, PAPER, HORIZONTAL_ALIGNMENT_RIGHT, bw)
		_text(run.rivals[run.foe].name, Vector2(bars[1].position.x, 30), 11, THEIRS)
	else:
		# Portrait: theirs on top, yours underneath, a line between.
		var mid := S.y * 0.5
		halves = [Rect2(off + 8, mid + 8, S.x - off - 16, S.y - 48 - mid - 8), Rect2(off + 8, 68, S.x - off - 16, mid - 76)]
		draw_line(Vector2(off, mid), Vector2(S.x - 6, mid), CELL, 2.0)
		bars = [Rect2(off + 20, S.y - 34, S.x - off - 40, 12), Rect2(off + 20, 50, S.x - off - 40, 12)]
		_health(0, bars[0], false)
		_health(1, bars[1], false)
		_text("YOU", Vector2(off + 20, S.y - 40), 12)
		_text(run.rivals[run.foe].name, Vector2(off + 20, 45), 12, THEIRS)
	# Each side's tiles as big as fit its half (ORBIT_MIN to ORBIT_TILE); past
	# that the orbits close in, so outer clumps can pass over each other.
	for s in 2:
		var room := minf(halves[s].size.x, halves[s].size.y) * 0.5 - 2.0
		var edge: float = orbits[s][1]
		var outer: float = orbits[s][2]
		var c := ORBIT_TILE
		var squeeze := 1.0
		if edge > 0.0:
			c = clampf(room / edge, ORBIT_MIN, ORBIT_TILE)
			if edge * c > room and edge > outer:
				squeeze = maxf(0.0, (room - outer * c) / ((edge - outer) * c))
		_orbit(s, halves[s].get_center(), c, squeeze)
	# Strikes in flight: a small square from the word to the other board's health.
	for sh in fight.shots:
		var from: Vector2 = cell_at[sh["side"]].get(sh["from"], halves[sh["side"]].get_center())
		var to: Vector2 = bars[1 - sh["side"]].get_center()
		var t: float = clampf(sh["t"] / 0.3, 0.0, 1.0)
		var p := from.lerp(to, t)
		draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), PICK if sh["side"] == 0 else THEIRS)
	_fight_list(S, Rect2(off - lw, 30, lw, S.y - 30), S.x > S.y)
	_text("ROUND %d" % run.round_no, Vector2(10, 18), 15)
	_button(Rect2(S.x - 56, 4, 48, 24), "x%d" % speed, "speed")
	if fight.winner >= 0:
		var won := fight.winner == 0
		draw_rect(Rect2(0, S.y * 0.5 - 40, S.x, 64), Color(INK, 0.85))
		_text("VICTORY" if won else "DEFEAT", Vector2(0, S.y * 0.5 - 2), 30, PAPER, HORIZONTAL_ALIGNMENT_CENTER, S.x)
		var got := "+%d GOLD" % (Run.CONDENSED_GOLD if run.condensed else (Run.WIN_GOLD if won else Run.LOSE_GOLD))
		if not won:
			got += "    -%d LIVES" % run.loss_cost()
		_text(got, Vector2(0, S.y * 0.5 + 16), 13, PICK, HORIZONTAL_ALIGNMENT_CENTER, S.x)


## Where a square sits on a board's grid, one tile width apart.
func _grid_at(b: Board, p: Vector2i) -> Vector2:
	return Vector2(p.x + p.y * 0.5, p.y * HEX_ROW) if b.hex else Vector2(p)


## A board's clumps set up to orbit, in tile widths: [units, how far out the
## outermost reaches]. The biggest clump (or two of a size) sits in the middle;
## the rest circle it, one orbit each, smaller ones further out. Clumps within
## a letter of each other's size pair up and circle each other.
func _orbits(b: Board) -> Array:
	var bodies := []
	for g in b.clumps():
		var mid := Vector2.ZERO
		for p in g:
			mid += _grid_at(b, p)
		mid /= g.size()
		var base := {}
		var rad := 0.0
		for p in g:
			base[p] = _grid_at(b, p) - mid
			rad = maxf(rad, (base[p] as Vector2).length() + 0.55)
		bodies.append({"cells": g, "base": base, "rad": rad, "mass": float(g.size())})
	var units := []
	var i := 0
	while i < bodies.size():
		var one: Dictionary = bodies[i]
		if i + 1 < bodies.size() and one["mass"] - bodies[i + 1]["mass"] <= 1.0:
			var two: Dictionary = bodies[i + 1]
			# Each sits off the shared middle by the other's share of the weight.
			var sep: float = one["rad"] + two["rad"] + ORBIT_GAP
			var d0: float = sep * two["mass"] / (one["mass"] + two["mass"])
			units.append({"bodies": [one, two], "arms": [d0, d0 - sep], "rad": maxf(d0 + one["rad"], sep - d0 + two["rad"])})
			i += 2
		else:
			units.append({"bodies": [one], "arms": [0.0], "rad": one["rad"]})
			i += 1
	# The rest share orbits, evenly spaced round each one, as many as fit.
	var rings := []
	var edge := 0.0
	for n in units.size():
		var u: Dictionary = units[n]
		if n == 0:
			u["orbit"] = 0.0
			edge = u["rad"]
			continue
		if not rings.is_empty():
			var ring: Array = rings[-1]
			var r: float = ring[0]["orbit"]
			var widest: float = ring[0]["rad"]
			if (ring.size() + 1) * (widest * 2.0 + ORBIT_GAP) <= TAU * r:
				u["orbit"] = r
				ring.append(u)
				continue
			edge = r + widest
		u["orbit"] = edge + ORBIT_GAP + u["rad"]
		rings.append([u])
	if not rings.is_empty():
		edge = rings[-1][0]["orbit"] + rings[-1][0]["rad"]
	units[0]["period"] = 1.0
	units[0]["phase"] = 0.0
	for ri in rings.size():
		for j in rings[ri].size():
			rings[ri][j]["period"] = lerpf(ORBIT_SLOW, ORBIT_FAST, ri / maxf(1.0, rings.size() - 1.0))
			rings[ri][j]["phase"] = ri * 2.4 + j * TAU / rings[ri].size()
	var outer: float = units[0]["rad"] if rings.is_empty() else rings[-1][0]["rad"]
	return [units, edge, outer]


## A side's clumps, moving round the middle ctr, tiles c across.
func _orbit(s: int, ctr: Vector2, c: float, squeeze := 1.0) -> void:
	var b: Board = fight.boards[s]
	var ws := b.words()
	var cols := _colours(b)
	cell_at[s].clear()
	var units: Array = orbits[s][0]
	for n in units.size():
		var u: Dictionary = units[n]
		var at: Vector2 = ctr + Vector2.from_angle(u["phase"] + TAU * clock / u["period"]) * u["orbit"] * c * squeeze
		var pair := Vector2.from_angle(u["phase"] + TAU * clock / PAIR_TURN)
		for j in u["bodies"].size():
			var turn := TAU * clock / SHIP_TURN
			if n > 0 or u["bodies"].size() > 1:
				turn = (TAU * clock / SPIN + u["phase"]) * (1.0 if (n + j) % 2 == 0 else -1.0)
			_clump(s, b, u["bodies"][j], at + pair * u["arms"][j] * c, c, turn, ws, cols)


## One clump of a side's letters, its middle at ctr, turned by angle; the
## tiles turn with it, the letters on them stay upright.
func _clump(s: int, b: Board, body: Dictionary, ctr: Vector2, c: float, angle: float, ws: Array, cols: Dictionary) -> void:
	hex_tilt = angle - snappedf(angle, _turn_step(b))
	var inset := maxf(1.5, c * 0.07)
	var tiles := {}
	for p in body["cells"]:
		var at: Vector2 = ctr + ((body["base"][p] as Vector2) * c).rotated(angle)
		cell_at[s][p] = at
		var r := Rect2(at - Vector2(c, c) * 0.5 + Vector2(1, 1), Vector2(c - 2, c - 2))
		_shape(r, PICK if fight.fired[s].get(p, 99.0) < 0.25 else CELL)
		tiles[p] = r.grow(-inset)
	for i in ws.size():
		var way: Array = ws[i]["path"]
		if not tiles.has(way[0]):
			continue
		var col: Color = KINDS[Letters.main_kind(ws[i]["text"])]
		for q in way.size() - 1:
			_join(tiles[way[q]], tiles[way[q + 1]], col, true)
			if Board.is_bend(b.cells[way[q + 1]]):
				cols[way[q + 1]] = col
	for p in tiles:
		_tile(tiles[p], b.cells[p], cols[p], false, b.source.get(p, ""))
		if fight.is_frozen(s, p):
			_shape(tiles[p], Color(FROST, 0.45))
	hex_tilt = 0.0


## Every word in the fight, each side's in its own part, split by the same
## line as the fight (side by side in landscape, theirs over yours in
## portrait). Each part: the side's totals at the top, then its words longest
## first, each with what one strike does in a column to its left; a word
## lights up as it strikes. Swipe it away to the left; while it's away, a tab
## at the left edge (or a swipe from there) brings it back.
func _fight_list(S: Vector2, r: Rect2, landscape: bool) -> void:
	list_rect = r
	if list_t <= 0.0:
		var tab := Rect2(0, S.y * 0.5 - 28, 12, 56)
		draw_rect(tab, CELL)
		draw_colored_polygon(PackedVector2Array([Vector2(3, S.y * 0.5 - 6), Vector2(9, S.y * 0.5), Vector2(3, S.y * 0.5 + 6)]), PAPER_DARK)
		return
	draw_rect(r, Color("#2b241d"))
	draw_rect(Rect2(r.end.x - 2, r.position.y, 2, r.size.y), CELL)
	if landscape:
		var half := floorf((r.size.x - 4.0) * 0.5)
		list_parts = [Rect2(r.position.x, r.position.y, half, r.size.y), Rect2(r.position.x + half + 2, r.position.y, half, r.size.y)]
		draw_line(Vector2(r.position.x + half + 1, r.position.y), Vector2(r.position.x + half + 1, r.end.y), CELL, 2.0)
	else:
		var mid := S.y * 0.5
		list_parts = [Rect2(r.position.x, mid + 1, r.size.x - 2, r.end.y - mid - 1), Rect2(r.position.x, r.position.y, r.size.x - 2, mid - 1 - r.position.y)]
		draw_line(Vector2(r.position.x, mid), Vector2(r.end.x, mid), CELL, 2.0)
	for side in 2:
		_side_list(side, list_parts[side])
	draw_rect(Rect2(r.position.x, 0, r.size.x - 2, r.position.y), BG)


func _side_list(side: int, r: Rect2) -> void:
	var b: Board = fight.boards[side]
	var rows := []
	var total := {"dmg": 0.0, "pierce": 0.0, "poison": 0.0, "freeze": 0.0, "shield": 0.0, "heal": 0.0}
	for e in fight.strikers[side]:
		# Groups: words spelled into a tile, then words the tiles make on the
		# board, then letters in no word.
		var group := 2
		if e.has("text"):
			group = 0 if str(e["key"]).begins_with("tile") else 1
		rows.append([e.get("text", b.cells[e["cells"][0]]), e, e.has("text"), group])
		for k in total:
			total[k] += e[k]
	rows.sort_custom(func(x, y):
		if x[3] != y[3]:
			return x[3] < y[3]
		if x[0].length() != y[0].length():
			return x[0].length() > y[0].length()
		return x[1]["dmg"] > y[1]["dmg"])
	var col := PAPER if side == 0 else THEIRS
	var num := 28.0  # the numbers' column
	var x := r.position.x + 4
	var y := r.position.y + 4
	# The totals, numbers in the same column as the words' below.
	total["defence"] = fight.defence[side]
	for t in ["dmg", "pierce", "poison", "freeze", "defence", "shield", "heal"]:
		_text(("%d" % roundi(total[t])) if t == "defence" or total[t] >= 99.95 else "%.1f" % total[t], Vector2(x, y + 11), 11, col, HORIZONTAL_ALIGNMENT_RIGHT, num)
		_text("ATTACK" if t == "dmg" else t.to_upper(), Vector2(x + num + 4, y + 11), 10, KINDS.get(t, PAPER_DARK))
		y += 14
	y += 3
	draw_line(Vector2(x, y), Vector2(r.end.x - 4, y), CELL, 1.0)
	var top := y + 3
	var step := 15.0
	var gap := 8.0  # between the groups, with a line
	var groups := {}
	for row in rows:
		groups[row[3]] = true
	list_scroll[side] = clampf(list_scroll[side], 0.0, maxf(0.0, rows.size() * step + (groups.size() - 1) * gap + 4.0 - (r.end.y - top)))
	y = top - list_scroll[side]
	var last := -1
	for row in rows:
		if last >= 0 and row[3] != last:
			if y + gap * 0.5 >= top and y + gap * 0.5 <= r.end.y:
				draw_line(Vector2(x, y + gap * 0.5 - 1), Vector2(r.end.x - 4, y + gap * 0.5 - 1), CELL, 1.0)
			y += gap
		last = row[3]
		if y + step > r.end.y:
			break
		if y >= top:
			var line := Rect2(r.position.x + 2, y, r.size.x - 4, step - 1)
			if fight.struck[side].get(row[1]["key"], 99.0) < 0.25:
				draw_rect(line, Color(PICK, 0.35))
			_text("%.1f" % row[1]["dmg"], Vector2(x, y + 11), 10, PAPER_DARK, HORIZONTAL_ALIGNMENT_RIGHT, num)
			_text(row[0], Vector2(x + num + 4, y + 11), 11, col if row[2] else col.darkened(0.35))
		y += step


func _over(S: Vector2) -> void:
	draw_rect(Rect2(0, S.y * 0.5 - 70, S.x, 120), Color(INK, 0.9))
	var place := run.finish()
	_text("YOU WIN" if place == 1 else "THE RUN IS OVER", Vector2(0, S.y * 0.5 - 30), 26, PAPER, HORIZONTAL_ALIGNMENT_CENTER, S.x)
	var nth: String = {1: "1ST", 2: "2ND", 3: "3RD"}.get(place, "%dTH" % place)
	_text("%s OF %d" % [nth, Run.RIVALS + 1], Vector2(0, S.y * 0.5 - 8), 14, PAPER, HORIZONTAL_ALIGNMENT_CENTER, S.x)
	if place == 1 and run.endless:
		_button(Rect2(S.x * 0.5 - 159, S.y * 0.5 + 6, 102, 30), "KEEP GOING", "keep_going", 0, true, PICK)
		_button(Rect2(S.x * 0.5 - 51, S.y * 0.5 + 6, 102, 30), "AGAIN", "again")
		_button(Rect2(S.x * 0.5 + 57, S.y * 0.5 + 6, 102, 30), "MENU", "menu")
		return
	_button(Rect2(S.x * 0.5 - 126, S.y * 0.5 + 6, 120, 30), "AGAIN", "again", 0, true, PICK)
	_button(Rect2(S.x * 0.5 + 6, S.y * 0.5 + 6, 120, 30), "MENU", "menu")


# ---------------------------------------------------------------- updates (phones)

func _check_update() -> void:
	if http == null:
		http = HTTPRequest.new()
		add_child(http)
		http.request_completed.connect(_on_release)
	update_state = "checking"
	if http.request(Update.API, ["User-Agent: Wordclash", "Accept: application/vnd.github+json"]) != OK:
		update_state = "failed"


func _on_release(result_code: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var rel := {}
	if result_code == HTTPRequest.RESULT_SUCCESS and code == 200:
		rel = Update.read_release(body.get_string_from_utf8())
	if rel.is_empty():
		update_state = "failed"
		update_go = false
		return
	update_tag = rel.tag
	update_url = rel.url
	update_page = rel.page
	update_state = "new" if Update.newer(update_tag, Update.current()) else "latest"
	if update_state == "latest" and update_asked:
		update_note = 2.0
	update_asked = false
	# Tapped: whatever is newest now, not what was newest when the game opened.
	if update_go and update_state == "new":
		if OS.get_name() != "Android":
			OS.shell_open(update_page)
		elif update_have == update_tag and FileAccess.file_exists(Update.APK):
			update_state = "ready"
			Update.install()
		else:
			_download_update()
	update_go = false


func _download_update() -> void:
	if download == null:
		download = HTTPRequest.new()
		download.use_threads = true
		download.download_file = Update.APK
		add_child(download)
		download.request_completed.connect(_on_downloaded)
	update_state = "downloading"
	if download.request(update_url, ["User-Agent: Wordclash"]) != OK:
		update_state = "download_failed"


func _on_downloaded(result_code: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if result_code != HTTPRequest.RESULT_SUCCESS or code != 200 or not FileAccess.file_exists(Update.APK):
		update_state = "download_failed"
		return
	update_state = "ready"
	update_have = update_tag
	Update.install()


func update_label() -> String:
	match update_state:
		"checking":
			return "CHECKING..."
		"latest":
			return "UP TO DATE" if update_note > 0.0 else "UPDATE"
		"new":
			return "UPDATE TO " + update_tag.to_upper()
		"downloading":
			var size := download.get_body_size()
			if size > 0:
				return "DOWNLOADING %d" % (100 * download.get_downloaded_bytes() / size)
			return "DOWNLOADING..."
		"ready":
			return "INSTALL " + update_tag
		"download_failed":
			return "FAILED. RETRY"
	return "UPDATE"


func update_tap() -> void:
	match update_state:
		"new", "download_failed", "ready":
			update_go = true
			_check_update()
		"checking", "downloading":
			pass
		_:
			update_asked = true
			_check_update()
