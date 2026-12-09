extends Node2D
## The whole game on one screen. CAMP: buy letters onto your rack, tap a rack
## letter then an empty square to place it (it stays there), tap a letter and
## DELETE to throw it away, buy more rows or columns, then FIGHT. FIGHT: the
## two boards hit each other by themselves; tap when it's over.
## Dev flags (after --): --march (straight into a fight), --board=CAT/A/T
## (rows, "." for empty), --rack=LETTERS --stage=N --seed=N --speed=N

const Update = preload("res://scripts/update.gd")

const BG := Color("#221c16")
const CELL := Color("#352d25")
const CELL_LINE := Color("#2a231d")
const PAPER := Color("#efe3c4")
const PAPER_DARK := Color("#8f8166")
const INK := Color("#17130f")
const PICK := Color("#e0a33c")
const THEIRS := Color("#d0604c")
const SHAPE_COL := {  # tiles, by what their shape does
	"sharp": Color("#d9907e"), "long": Color("#a9b8c6"), "round": Color("#a9c08a"),
	"loop": Color("#d6b47c"), "q": Color("#bba3c4"),
}

var run: Run
var fight: Fight
var mode := "camp"  # camp, fight, over
var sel_rack := -1
var sel_cell := Vector2i(-1, -1)
var speed := 1
var font: Font
var seed_value := -1
var buttons: Array = []  # [Rect2, action, arg], rebuilt every draw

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
	var flags := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		flags[kv[0]] = kv[1] if kv.size() > 1 else ""
	if flags.has("seed"):
		seed_value = int(flags["seed"])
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
	if flags.has("march"):
		_start_fight()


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
				sel_rack = -1 if run.rack.is_empty() else mini(sel_rack, run.rack.size() - 1)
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
		"update":
			update_tap()


func _end_fight() -> void:
	run.result(fight.winner == 0)
	mode = "over" if run.over() else "camp"


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	buttons.clear()
	var S := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, S), BG)
	if mode == "camp":
		_camp(S)
	else:
		_fight(S)
		if mode == "over":
			_over(S)


func _text(s: String, pos: Vector2, size: int, col := PAPER, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(font, pos, s, align, width, size, col)


func _button(r: Rect2, label: String, action: String, arg: Variant = 0, on := true, fill := PAPER) -> void:
	draw_rect(r, fill if on else PAPER_DARK)
	_text(label, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 5), 13, INK if on else Color(INK, 0.5), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	buttons.append([r, action, arg])


## A letter tile: coloured by its shape, its tier in the corner. Loose letters
## (in no word) are dimmed.
func _tile(r: Rect2, l: String, loose := false, corner := true) -> void:
	var fill: Color = SHAPE_COL[Letters.SHAPE[l]]
	if loose:
		fill = fill.lerp(CELL, 0.55)
	draw_rect(r, fill)
	var size := int(r.size.y * 0.62)
	_text(l, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + size * 0.36), size, INK, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if corner and r.size.y >= 20.0:
		var cs := maxi(7, int(r.size.y * 0.24))
		_text("%d" % Letters.TIER[l], Vector2(r.end.x - cs - 1, r.end.y - 2), cs, INK, HORIZONTAL_ALIGNMENT_RIGHT, cs)


## A board with its top-left at o, cells c across. hp: the fight's health per
## cell (or empty). fired/hurt: time since each cell struck / was struck.
func _board(b: Board, o: Vector2, c: float, action := "", hp := {}, fired := {}, hurt := {}) -> void:
	draw_rect(Rect2(o - Vector2(2, 2), Vector2(b.cols, b.rows) * c + Vector2(4, 4)), CELL_LINE)
	var in_word := {}
	for w in b.words():
		for p in w["cells"]:
			in_word[p] = true
	for y in b.rows:
		for x in b.cols:
			var p := Vector2i(x, y)
			var r := Rect2(o + Vector2(x, y) * c + Vector2(1, 1), Vector2(c - 2, c - 2))
			draw_rect(r, CELL)
			if action != "":
				buttons.append([r, action, p])
			if not b.cells.has(p):
				continue
			var l: String = b.cells[p]
			if fired.get(p, 99.0) < 0.25:
				draw_rect(r.grow(1.5), PICK)
			_tile(r, l, not in_word.has(p), c >= 24.0)
			if hurt.get(p, 99.0) < 0.12:
				draw_rect(r, Color(PAPER, 0.7))
			if hp.has(p):
				var f: float = hp[p] / Letters.hp(l)
				if f < 1.0:
					draw_rect(Rect2(r.position.x, r.end.y - 3, r.size.x, 3), INK)
					draw_rect(Rect2(r.position.x, r.end.y - 3, r.size.x * maxf(0.0, f), 3), THEIRS)
			if p == sel_cell:
				draw_rect(r, PICK, false, 2.0)


func _camp(S: Vector2) -> void:
	_text("STAGE %d" % run.stage, Vector2(10, 18), 15)
	_text("GOLD %d" % run.gold, Vector2(100, 18), 15, PICK)
	_text("LIVES %d" % run.lives, Vector2(180, 18), 15)
	_button(Rect2(S.x - 130, 4, 122, 20), update_label(), "update")
	# Your board.
	var b := run.board
	var c := floorf(minf(34.0, minf(266.0 / b.rows, 290.0 / b.cols)))
	_board(b, Vector2(12, 32), c, "cell")
	# The shop: price in the corner.
	var sx := 320.0
	var full := run.rack.size() >= Run.RACK
	for i in run.shop.size():
		var r := Rect2(sx + i * 42, 32, 38, 38)
		var l := run.shop[i]
		if l == "":
			draw_rect(r, CELL)
			continue
		_tile(r, l)
		if run.gold < Letters.price(l) or full:
			draw_rect(r, Color(BG, 0.55))
		buttons.append([r, "buy", i])
	_button(Rect2(sx + Run.SHOP_SIZE * 42, 32, 62, 38), "REROLL %d" % Run.REROLL, "reroll", 0, run.gold >= Run.REROLL)
	var g := run.grow_cost()
	_button(Rect2(sx, 78, 100, 24), "+ROW %d" % g, "grow", 0, run.gold >= g and b.rows < Board.MAX_SIZE)
	_button(Rect2(sx + 106, 78, 100, 24), "+COLUMN %d" % g, "grow", 1, run.gold >= g and b.cols < Board.MAX_SIZE)
	# What they bring.
	_text("THEY BRING", Vector2(sx, 124), 12, THEIRS)
	_board(run.enemy, Vector2(sx, 132), floorf(minf(18.0, 150.0 / run.enemy.rows)))
	# The rack.
	var ry := S.y - 46
	draw_rect(Rect2(8, ry - 4, Run.RACK * 40 + 6, 44), Color("#5e4a35"))
	for i in run.rack.size():
		var r := Rect2(12 + i * 40, ry, 36, 36)
		_tile(r, run.rack[i])
		if i == sel_rack:
			draw_rect(r.grow(1), PICK, false, 3.0)
		buttons.append([r, "rack", i])
	if sel_rack >= 0 or sel_cell.x >= 0:
		_button(Rect2(Run.RACK * 40 + 24, ry, 76, 36), "DELETE", "delete", 0, true, THEIRS)
	_button(Rect2(S.x - 110, ry - 4, 100, 44), "FIGHT", "fight", 0, not b.cells.is_empty(), PICK)


func _fight(S: Vector2) -> void:
	var a := fight.boards[0]
	var e := fight.boards[1]
	var rows := maxi(a.rows, e.rows)
	var c := floorf(minf(34.0, minf((S.y - 80.0) / rows, (S.x * 0.5 - 30.0) / maxi(a.cols, e.cols))))
	var mid := S.x * 0.5
	var top := 58.0
	var oa := Vector2(mid - 16 - a.cols * c, top)
	var oe := Vector2(mid + 16, top)
	# Each board's own health.
	for s in 2:
		var w := 150.0
		var x := mid - 16 - w if s == 0 else mid + 16
		var f: float = maxf(0.0, fight.core[s] / Fight.CORE)
		draw_rect(Rect2(x, 30, w, 12), CELL)
		var col := PAPER if s == 0 else THEIRS
		if fight.core_hurt[s] < 0.12:
			col = PICK
		draw_rect(Rect2(x + (0.0 if s == 1 else w * (1.0 - f)), 30, w * f, 12), col)
	_board(a, oa, c, "", fight.hp[0], fight.fired[0], fight.hurt[0])
	_board(e, oe, c, "", fight.hp[1], fight.fired[1], fight.hurt[1])
	# Hits in flight: a small square from the striker to what it hits.
	for sh in fight.shots:
		var o: Vector2 = oa if sh["side"] == 0 else oe
		var to_o: Vector2 = oe if sh["side"] == 0 else oa
		var from: Vector2 = o + (Vector2(sh["from"]) + Vector2(0.5, 0.5)) * c
		var to: Vector2
		if sh["to"].x < 0:
			to = Vector2(mid + 16 + 75 if sh["side"] == 0 else mid - 16 - 75, 36)
		else:
			to = to_o + (Vector2(sh["to"]) + Vector2(0.5, 0.5)) * c
		var k: float = clampf(sh["t"] / 0.3, 0.0, 1.0)
		var p := from.lerp(to, k)
		draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), PICK if sh["side"] == 0 else THEIRS)
	_text("STAGE %d" % run.stage, Vector2(10, 18), 15)
	_button(Rect2(S.x - 56, 4, 48, 22), "x%d" % speed, "speed")
	if fight.winner >= 0 and mode == "fight":
		var won := fight.winner == 0
		draw_rect(Rect2(0, S.y * 0.5 - 40, S.x, 64), Color(INK, 0.85))
		_text("VICTORY" if won else "DEFEAT", Vector2(0, S.y * 0.5 - 2), 30, PAPER, HORIZONTAL_ALIGNMENT_CENTER, S.x)
		_text("+%d GOLD" % (Run.WIN_GOLD if won else Run.LOSE_GOLD), Vector2(0, S.y * 0.5 + 16), 13, PICK, HORIZONTAL_ALIGNMENT_CENTER, S.x)


func _over(S: Vector2) -> void:
	draw_rect(Rect2(0, S.y * 0.5 - 70, S.x, 110), Color(INK, 0.9))
	_text("THE RUN IS OVER", Vector2(0, S.y * 0.5 - 30), 26, PAPER, HORIZONTAL_ALIGNMENT_CENTER, S.x)
	_text("STAGE %d" % run.stage, Vector2(0, S.y * 0.5 - 8), 14, PAPER, HORIZONTAL_ALIGNMENT_CENTER, S.x)
	_button(Rect2(S.x * 0.5 - 60, S.y * 0.5 + 4, 120, 28), "AGAIN", "again", 0, true, PICK)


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
