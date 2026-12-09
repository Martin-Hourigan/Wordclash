class_name Fight
extends RefCounted
## Two boards hitting each other. Side 0's front is its right-hand column,
## side 1's its left-hand one. Every word strikes on its own timer at the
## enemy's front letter in its row (a down word picks one of its rows); loose
## letters strike weakly on theirs. A row with nothing in it lets the hit
## through to the board itself. Letters that die break their words.

const EVERY := 3.0  # seconds between a word's strikes
const CORE := 40.0  # each board's own health
const LIMIT := 90.0  # after this, the board with more health left wins

var boards: Array[Board] = []
var hp: Array = [{}, {}]  # cell -> health
var core := [CORE, CORE]
var words: Array = [[], []]
var best: Array = [{}, {}]
var timers: Array = [{}, {}]
var shots: Array = []  # {side, from, to (Vector2i, or (-1,row) for the board), t}
var fired: Array = [{}, {}]  # cell -> time since it struck
var hurt: Array = [{}, {}]  # cell -> time since it was hit
var core_hurt := [99.0, 99.0]
var t := 0.0
var winner := -1
var rng := RandomNumberGenerator.new()


func _init(a: Board, b: Board, seed_value := -1) -> void:
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	boards = [a.copy(), b.copy()]
	for s in 2:
		for p in boards[s].cells:
			hp[s][p] = Letters.hp(boards[s].cells[p])
		_reword(s)


func _reword(s: int) -> void:
	words[s] = boards[s].words()
	best[s] = Board.longest(words[s])


func front(s: int) -> int:
	return boards[s].cols - 1 if s == 0 else 0


## Who strikes: [{key, cells, row choices, damage, every}].
func strikers(s: int) -> Array:
	var out := []
	var ws: Array = words[s]
	for i in ws.size():
		var w: Dictionary = ws[i]
		var dmg := 0.0
		var quick := false
		for p in w["cells"]:
			if best[s].get(p, -1) == i:
				dmg += Letters.hit(boards[s].cells[p])
			if boards[s].cells[p] == "Q":
				quick = true
		if dmg <= 0.0:
			continue
		var rws := []
		for p in w["cells"]:
			if not rws.has(p.y):
				rws.append(p.y)
		out.append({"key": "%s%s%s" % [w["text"], w["cells"][0], w["across"]], "cells": w["cells"],
			"rows": rws, "dmg": dmg * Letters.length_bonus(w["text"].length()),
			"every": EVERY * (0.5 if quick else 1.0), "pierce": _count(s, w["cells"], "long")})
	for p in boards[s].cells:
		if best[s].has(p):
			continue
		var l: String = boards[s].cells[p]
		out.append({"key": "loose%s" % p, "cells": [p], "rows": [p.y], "dmg": Letters.hit(l) * Letters.LOOSE,
			"every": EVERY * (0.5 if l == "Q" else 1.0), "pierce": 1 if Letters.SHAPE[l] == "long" else 0})
	return out


func _count(s: int, ps: Array, shape: String) -> int:
	var n := 0
	for p in ps:
		if Letters.SHAPE[boards[s].cells[p]] == shape:
			n += 1
	return n


func step(dt: float) -> void:
	for s in 2:
		for p in fired[s]:
			fired[s][p] += dt
		for p in hurt[s]:
			hurt[s][p] += dt
		core_hurt[s] += dt
	for sh in shots.duplicate():
		sh["t"] += dt
		if sh["t"] > 0.35:
			shots.erase(sh)
	if winner >= 0:
		return
	t += dt
	for s in 2:
		var seen := {}
		for k in strikers(s):
			seen[k["key"]] = true
			if not timers[s].has(k["key"]):
				timers[s][k["key"]] = k["every"] * rng.randf_range(0.4, 1.0)
			timers[s][k["key"]] -= dt
			if timers[s][k["key"]] <= 0.0:
				timers[s][k["key"]] += k["every"]
				_strike(s, k)
		for key in timers[s].keys():
			if not seen.has(key):
				timers[s].erase(key)
	for s in 2:
		if core[s] <= 0.0 or boards[s].cells.is_empty():
			winner = 1 - s
			return
	if t >= LIMIT:
		winner = 0 if core[0] / CORE > core[1] / CORE else 1


func _strike(s: int, k: Dictionary) -> void:
	var e := 1 - s
	var row: int = k["rows"][rng.randi() % k["rows"].size()]
	for p in k["cells"]:
		fired[s][p] = 0.0
	var origin: Vector2i = k["cells"][0]
	for p in k["cells"]:
		if p.y == row:
			origin = p
	# The enemy letters in that row, front first.
	var line := []
	var b := boards[e]
	if row < b.rows:
		for i in b.cols:
			var x: int = front(e) + (i if e == 1 else -i)
			var p := Vector2i(x, row)
			if b.cells.has(p):
				line.append(p)
	if line.is_empty():
		core[e] -= k["dmg"]
		core_hurt[e] = 0.0
		shots.append({"side": s, "from": origin, "to": Vector2i(-1, row), "t": 0.0})
		return
	var dmg: float = k["dmg"]
	for i in mini(line.size(), 1 + k["pierce"]):
		_hurt(e, line[i], dmg if i == 0 else dmg * 0.5)
		shots.append({"side": s, "from": origin, "to": line[i], "t": 0.0})


func _hurt(s: int, p: Vector2i, dmg: float) -> void:
	if best[s].has(p):
		var w: Dictionary = words[s][best[s][p]]
		dmg -= Letters.GUARD * _count(s, w["cells"], "round")
	hp[s][p] -= maxf(1.0, dmg)
	hurt[s][p] = 0.0
	if hp[s][p] <= 0.0:
		boards[s].cells.erase(p)
		hp[s].erase(p)
		_reword(s)


func play_out() -> int:
	while winner < 0:
		step(1.0 / 30.0)
	return winner
