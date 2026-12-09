extends Node2D
## Screens: MENU (play, options, update), OPTIONS (word colours, rotation),
## CAMP (buy letters onto your rack, tap a rack letter then an empty square to
## place it, tap a letter and DELETE to throw it away, buy rows or columns,
## then FIGHT) and FIGHT (the two boards hit each other by themselves; tap
## when it's over). Every screen lays itself out for portrait or landscape.
## Dev flags (after --): --march (straight into a fight), --camp, --options,
## --board=CAT/A/T (rows, "." for empty), --rack=LETTERS --stage=N --seed=N
## --speed=N --theme=N --portrait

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
const SHIELD := Color("#a9c08a")
const DULL := Color("#6a645c")  # board letters in no word
const SPARE := Color("#c4c2bb")  # letters in the shop and on the rack
## Word colours: each word on the board takes the next colour of the theme.
const THEMES := [
	["RAINBOW", ["#e8837a", "#f0a868", "#edd67a", "#9fd08a", "#7fc4d8", "#9fa8e8", "#c49be0"]],
	["SUNSET", ["#f4d28c", "#f2b880", "#ee9a7a", "#e57f84", "#c97aa0", "#9d86b8"]],
	["OCEAN", ["#c2e3f0", "#8fd3d0", "#74b9d6", "#a8e0c4", "#9cc6ee", "#6fa7c9"]],
	["FOREST", ["#c9d48a", "#a8c686", "#86b58f", "#d6c48a", "#9cc0a8", "#bfa77c"]],
	["CANDY", ["#f4a6c6", "#b8a6f0", "#a6e0f0", "#f6d6a0", "#a8ecc4", "#f0b0a0"]],
	["EARTH", ["#e0c49a", "#d4a373", "#b8b07a", "#c99a8a", "#c0a080", "#a8a890"]],
]
const ROTATIONS := ["AUTO", "PORTRAIT", "LANDSCAPE"]
const SETTINGS := "user://settings.cfg"

var run: Run
var fight: Fight
var mode := "menu"  # menu, options, camp, fight, over
var sel_rack := -1
var sel_cell := Vector2i(-1, -1)
var speed := 1
var font: Font
var seed_value := -1
var buttons: Array = []  # [Rect2, action, arg], rebuilt every draw
var theme_i := 0
var rotate_mode := "AUTO"
var palette: Array[Color] = []
var box := StyleBoxFlat.new()

# updates (phones): the latest release on GitHub, downloaded and handed to the installer
var http: HTTPRequest
var download: HTTPRequest
var update_state := ""
var update_tag := ""
var update_url := ""
var update_page := ""
var update_asked := false
var update_note := 0.0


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
	if flags.has("theme"):
		_set_theme(int(flags["theme"]))
	if flags.has("portrait"):
		get_window().size = Vector2i(720, 1440)
	run = Run.new(seed_value)
	if flags.has("stage"):
		# The rival plays the rounds up to that stage.
		for i in int(flags["stage"]) - 1:
			run.result(true)
	if flags.has("march") and not flags.has("board"):
		flags["board"] = "SWORD/O..../WAKE"
	if flags.has("board"):
		var lines := str(flags["board"]).to_upper().split("/")
		for y in lines.size():
			for x in lines[y].length():
				if lines[y][x] != ".":
					run.board.place(Vector2i(x, y), lines[y][x])
	if flags.has("rack"):
		for l in str(flags["rack"]).to_upper():
			run.rack.append(l)
	if flags.has("speed"):
		speed = int(flags["speed"])
	if FileAccess.file_exists(Update.APK):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Update.APK))
	if OS.get_name() == "Android":
		_check_update()
	for f in ["camp", "board", "rack", "stage"]:
		if flags.has(f):
			mode = "camp"
	if flags.has("options"):
		mode = "options"
	if flags.has("march"):
		_start_fight()


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	_set_theme(int(cfg.get_value("look", "theme", 0)))
	rotate_mode = str(cfg.get_value("look", "rotation", "AUTO"))
	if not rotate_mode in ROTATIONS:
		rotate_mode = "AUTO"
	_apply_rotation()


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("look", "theme", theme_i)
	cfg.set_value("look", "rotation", rotate_mode)
	cfg.save(SETTINGS)


func _set_theme(i: int) -> void:
	theme_i = clampi(i, 0, THEMES.size() - 1)
	palette.clear()
	for c in THEMES[theme_i][1]:
		palette.append(Color(c))


func _apply_rotation() -> void:
	var o := {"AUTO": DisplayServer.SCREEN_SENSOR, "PORTRAIT": DisplayServer.SCREEN_SENSOR_PORTRAIT,
		"LANDSCAPE": DisplayServer.SCREEN_SENSOR_LANDSCAPE}
	DisplayServer.screen_set_orientation(o[rotate_mode])


func _notification(what: int) -> void:
	# The phone's back button: back to the menu, or out from the menu.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if mode == "menu":
			get_tree().quit()
		else:
			mode = "menu"


func _start_fight() -> void:
	if run.board.cells.is_empty():
		return
	sel_rack = -1
	sel_cell = Vector2i(-1, -1)
	fight = Fight.new(run.board, run.enemy, seed_value)
	mode = "fight"


func _process(dt: float) -> void:
	update_note = maxf(0.0, update_note - dt)
	if mode == "fight":
		for i in speed:
			fight.step(dt)
	queue_redraw()


func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		return
	var p: Vector2 = e.position
	for b in buttons:
		if (b[0] as Rect2).has_point(p):
			_act(b[1], b[2])
			return
	if mode == "fight" and fight.winner >= 0:
		_end_fight()
	elif mode == "camp":
		sel_rack = -1
		sel_cell = Vector2i(-1, -1)


func _act(what: String, arg: Variant) -> void:
	match what:
		"buy":
			run.buy(arg)
		"reroll":
			run.reroll()
		"rack":
			sel_cell = Vector2i(-1, -1)
			sel_rack = -1 if sel_rack == arg else arg
		"cell":
			var c: Vector2i = arg
			if run.board.cells.has(c):
				sel_rack = -1
				sel_cell = Vector2i(-1, -1) if sel_cell == c else c
			elif sel_rack >= 0 and run.place(sel_rack, c):
				sel_rack = -1
		"delete":
			if sel_cell.x >= 0:
				run.delete(sel_cell)
			elif sel_rack >= 0:
				run.delete_rack(sel_rack)
			sel_rack = -1
			sel_cell = Vector2i(-1, -1)
		"grow":
			run.grow(arg == 1)
		"fight":
			_start_fight()
		"speed":
			speed = {1: 2, 2: 4, 4: 1}[speed]
		"again":
			run = Run.new(seed_value)
			mode = "camp"
		"play":
			if run.over():
				run = Run.new(seed_value)
			mode = "fight" if fight != null else "camp"
		"menu":
			mode = "menu"
		"options":
			mode = "options"
		"theme":
			_set_theme(arg)
			_save_settings()
		"rotate":
			rotate_mode = arg
			_apply_rotation()
			_save_settings()
		"update":
			update_tap()


func _end_fight() -> void:
	run.result(fight.winner == 0)
	fight = null
	mode = "over" if run.over() else "camp"


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	buttons.clear()
	var S := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, S), BG)
	match mode:
		"menu":
			_menu(S)
		"options":
			_options(S)
		"camp":
			_camp(S)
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
	box.set_corner_radius_all(int(minf(r.size.x, r.size.y) * 0.22))
	draw_style_box(box, r)


func _button(r: Rect2, label: String, action: String, arg: Variant = 0, on := true, fill := PAPER) -> void:
	_round(r, fill if on else PAPER_DARK)
	_text(label, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 5), 13, INK if on else Color(INK, 0.5), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	buttons.append([r, action, arg])


## A letter tile, its tier in the corner.
func _tile(r: Rect2, l: String, fill := SPARE, corner := true) -> void:
	_round(r, fill)
	var size := int(r.size.y * 0.62)
	_text(l, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + size * 0.36), size, INK, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if corner and r.size.y >= 20.0:
		var cs := maxi(7, int(r.size.y * 0.24))
		_text("%d" % Letters.TIER[l], Vector2(r.end.x - cs - 2, r.end.y - 3), cs, INK, HORIZONTAL_ALIGNMENT_RIGHT, cs)


## Each board letter's colour: its word's (the longest, if it's in two), or
## dull if it's in no word.
func _colours(b: Board) -> Dictionary:
	var best := Board.longest(b.words())
	var out := {}
	for p in b.cells:
		out[p] = palette[best[p] % palette.size()] if best.has(p) else DULL
	return out


## A board with its top-left at o, squares c across. In a fight, side: which
## board it is (for its struck and frozen letters).
func _board(b: Board, o: Vector2, c: float, action := "", side := -1) -> void:
	draw_rect(Rect2(o - Vector2(2, 2), Vector2(b.cols, b.rows) * c + Vector2(4, 4)), CELL_LINE)
	var cols := _colours(b)
	var inset := maxf(1.5, c * 0.07)
	for y in b.rows:
		for x in b.cols:
			var p := Vector2i(x, y)
			var r := Rect2(o + Vector2(x, y) * c + Vector2(1, 1), Vector2(c - 2, c - 2))
			draw_rect(r, CELL)
			if action != "":
				buttons.append([r, action, p])
			if not b.cells.has(p):
				continue
			var t := r.grow(-inset)
			if side >= 0 and fight.fired[side].get(p, 99.0) < 0.25:
				_round(r, PICK)
			_tile(t, b.cells[p], cols[p], c >= 24.0)
			if side >= 0 and fight.is_frozen(side, p):
				_round(t, Color(FROST, 0.45))
			if p == sel_cell:
				_round(t.grow(1), PICK, false, 3)


func _menu(S: Vector2) -> void:
	var title := "WORDCLASH"
	var c := floorf(minf(40.0, (S.x - 24.0) / title.length()))
	var x0 := (S.x - c * title.length()) * 0.5
	var y0 := floorf(S.y * 0.3 - c)
	for i in title.length():
		_tile(Rect2(x0 + i * c + 1, y0, c - 2, c - 2), title[i], palette[i % palette.size()], false)
	var w := 200.0
	var x := (S.x - w) * 0.5
	var y := y0 + c + 30.0
	_button(Rect2(x, y, w, 40), "PLAY", "play", 0, true, PICK)
	_button(Rect2(x, y + 50, w, 34), "OPTIONS", "options")
	_button(Rect2(x, y + 94, w, 34), update_label(), "update")
	_text("v" + str(ProjectSettings.get_setting("application/config/version")), Vector2(0, S.y - 10), 11, PAPER_DARK, HORIZONTAL_ALIGNMENT_CENTER, S.x)


func _options(S: Vector2) -> void:
	var wide := S.x > S.y
	var x := 16.0
	var y := 34.0
	_text("WORD COLOURS", Vector2(x, y), 15)
	y += 10.0
	for i in THEMES.size():
		var r := Rect2(x, y + i * 40, 300, 34)
		_round(r, CELL)
		if i == theme_i:
			_round(r, PICK, false, 2)
		_text(THEMES[i][0], Vector2(r.position.x + 10, r.position.y + 22), 13)
		var cols: Array = THEMES[i][1]
		for k in cols.size():
			_round(Rect2(r.position.x + 110 + k * 26, r.position.y + 5, 24, 24), Color(cols[k]))
		buttons.append([r, "theme", i])
	if wide:
		x = 340.0
		y = 34.0
	else:
		y += THEMES.size() * 40 + 30
	_text("ROTATION", Vector2(x, y), 15)
	for i in ROTATIONS.size():
		var r := Rect2(x + i * 98, y + 10, 92, 32)
		_button(r, ROTATIONS[i], "rotate", ROTATIONS[i], true, PICK if rotate_mode == ROTATIONS[i] else PAPER)
	_button(Rect2(S.x - 116, S.y - 50, 100, 36), "BACK", "menu")


func _camp(S: Vector2) -> void:
	_text("STAGE %d" % run.stage, Vector2(10, 18), 15)
	_text("GOLD %d" % run.gold, Vector2(100, 18), 15, PICK)
	_text("LIVES %d" % run.lives, Vector2(180, 18), 15)
	_button(Rect2(S.x - 70, 4, 62, 22), "MENU", "menu")
	var b := run.board
	var g := run.grow_cost()
	var full := run.rack.size() >= Run.RACK
	var selected := sel_rack >= 0 or sel_cell.x >= 0
	if S.x > S.y:
		# Landscape: the board on the left, the shop on the right, the rack along the bottom.
		var sx := maxf(320.0, S.x - 326.0)
		var c := floorf(minf(46.0, minf((S.y - 94.0) / b.rows, (sx - 30.0) / b.cols)))
		_board(b, Vector2(12, 32), c, "cell")
		_shop(Vector2(sx, 32), 38.0, 42.0, Rect2(sx + Run.SHOP_SIZE * 42, 32, 62, 38), full)
		_button(Rect2(sx, 78, 100, 26), "+ROW %d" % g, "grow", 0, run.gold >= g and b.rows < Board.MAX_SIZE)
		_button(Rect2(sx + 106, 78, 100, 26), "+COLUMN %d" % g, "grow", 1, run.gold >= g and b.cols < Board.MAX_SIZE)
		var ry := S.y - 46
		_rack(Vector2(12, ry), 36.0, 40.0)
		if selected:
			_button(Rect2(Run.RACK * 40 + 24, ry, 76, 36), "DELETE", "delete", 0, true, THEIRS)
		_button(Rect2(S.x - 110, ry - 4, 100, 44), "FIGHT", "fight", 0, not b.cells.is_empty(), PICK)
		return
	# Portrait: the board on top, then the shop, the rack, and FIGHT at the bottom.
	var fy := S.y - 54
	var ry := fy - 54
	var gy := ry - 40
	var sy := gy - 52
	var top := 34.0
	var c := floorf(minf(48.0, minf((S.x - 20.0) / b.cols, (sy - 12.0 - top) / b.rows)))
	var o := Vector2(floorf((S.x - b.cols * c) * 0.5), floorf(top + (sy - 12.0 - top - b.rows * c) * 0.5))
	_board(b, o, c, "cell")
	_shop(Vector2(8, sy), 40.0, 44.0, Rect2(8 + Run.SHOP_SIZE * 44, sy, S.x - 16 - Run.SHOP_SIZE * 44, 40), full)
	_button(Rect2(8, gy, 104, 30), "+ROW %d" % g, "grow", 0, run.gold >= g and b.rows < Board.MAX_SIZE)
	_button(Rect2(118, gy, 118, 30), "+COLUMN %d" % g, "grow", 1, run.gold >= g and b.cols < Board.MAX_SIZE)
	if selected:
		_button(Rect2(S.x - 112, gy, 104, 30), "DELETE", "delete", 0, true, THEIRS)
	_rack(Vector2(floorf((S.x - Run.RACK * 44) * 0.5) + 2, ry), 40.0, 44.0)
	_button(Rect2(8, fy, S.x - 16, 44), "FIGHT", "fight", 0, not b.cells.is_empty(), PICK)


## The shop's letters from o, price in the corner, and REROLL in rr.
func _shop(o: Vector2, size: float, step: float, rr: Rect2, full: bool) -> void:
	for i in run.shop.size():
		var r := Rect2(o.x + i * step, o.y, size, size)
		var l := run.shop[i]
		if l == "":
			_round(r, CELL)
			continue
		_tile(r, l)
		if run.gold < Letters.price(l) or full:
			_round(r, Color(BG, 0.55))
		buttons.append([r, "buy", i])
	_button(rr, "REROLL %d" % Run.REROLL, "reroll", 0, run.gold >= Run.REROLL)


func _rack(o: Vector2, size: float, step: float) -> void:
	_round(Rect2(o - Vector2(4, 4), Vector2(Run.RACK * step - step + size + 8, size + 8)), Color("#5e4a35"))
	for i in run.rack.size():
		var r := Rect2(o.x + i * step, o.y, size, size)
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
	var g: float = fight.shield[s] / Fight.SHIELD_MAX
	if g > 0.0:
		draw_rect(Rect2(r.position.x + (r.size.x * (1.0 - g) if from_right else 0.0), r.end.y + 2, r.size.x * g, 4), SHIELD)


func _fight(S: Vector2) -> void:
	var a := fight.boards[0]
	var e := fight.boards[1]
	var oa: Vector2
	var oe: Vector2
	var c: float
	var bars: Array[Rect2] = []
	if S.x > S.y:
		# Landscape: side by side, health bars over the middle.
		var mid := S.x * 0.5
		c = floorf(minf(34.0, minf((S.y - 80.0) / maxi(a.rows, e.rows), (mid - 30.0) / maxi(a.cols, e.cols))))
		oa = Vector2(mid - 16 - a.cols * c, 58)
		oe = Vector2(mid + 16, 58)
		bars = [Rect2(mid - 166, 30, 150, 12), Rect2(mid + 16, 30, 150, 12)]
		_health(0, bars[0], true)
		_health(1, bars[1], false)
	else:
		# Portrait: theirs on top, yours underneath, health bars at the top and bottom.
		var mid := S.y * 0.5
		c = floorf(minf(40.0, minf((S.x - 20.0) / maxi(a.cols, e.cols), (mid - 70.0) / maxi(a.rows, e.rows))))
		oe = Vector2(floorf((S.x - e.cols * c) * 0.5), mid - 10 - e.rows * c)
		oa = Vector2(floorf((S.x - a.cols * c) * 0.5), mid + 10)
		bars = [Rect2(20, S.y - 34, S.x - 40, 12), Rect2(20, 38, S.x - 40, 12)]
		_health(0, bars[0], false)
		_health(1, bars[1], false)
	_board(a, oa, c, "", 0)
	_board(e, oe, c, "", 1)
	# Strikes in flight: a small square from the word to the other board's health.
	for sh in fight.shots:
		var o: Vector2 = oa if sh["side"] == 0 else oe
		var from: Vector2 = o + (Vector2(sh["from"]) + Vector2(0.5, 0.5)) * c
		var to: Vector2 = bars[1 - sh["side"]].get_center()
		var k: float = clampf(sh["t"] / 0.3, 0.0, 1.0)
		var p := from.lerp(to, k)
		draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), PICK if sh["side"] == 0 else THEIRS)
	_text("STAGE %d" % run.stage, Vector2(10, 18), 15)
	_button(Rect2(S.x - 56, 4, 48, 24), "x%d" % speed, "speed")
	if fight.winner >= 0:
		var won := fight.winner == 0
		draw_rect(Rect2(0, S.y * 0.5 - 40, S.x, 64), Color(INK, 0.85))
		_text("VICTORY" if won else "DEFEAT", Vector2(0, S.y * 0.5 - 2), 30, PAPER, HORIZONTAL_ALIGNMENT_CENTER, S.x)
		_text("+%d GOLD" % (Run.WIN_GOLD if won else Run.LOSE_GOLD), Vector2(0, S.y * 0.5 + 16), 13, PICK, HORIZONTAL_ALIGNMENT_CENTER, S.x)


func _over(S: Vector2) -> void:
	draw_rect(Rect2(0, S.y * 0.5 - 70, S.x, 120), Color(INK, 0.9))
	_text("THE RUN IS OVER", Vector2(0, S.y * 0.5 - 30), 26, PAPER, HORIZONTAL_ALIGNMENT_CENTER, S.x)
	_text("STAGE %d" % run.stage, Vector2(0, S.y * 0.5 - 8), 14, PAPER, HORIZONTAL_ALIGNMENT_CENTER, S.x)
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
		return
	update_tag = rel.tag
	update_url = rel.url
	update_page = rel.page
	update_state = "new" if Update.newer(update_tag, Update.current()) else "latest"
	if update_state == "latest" and update_asked:
		update_note = 2.0
	update_asked = false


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
		"new", "download_failed":
			if OS.get_name() == "Android":
				_download_update()
			else:
				OS.shell_open(update_page)
		"ready":
			Update.install()
		"checking", "downloading":
			pass
		_:
			update_asked = true
			_check_update()
