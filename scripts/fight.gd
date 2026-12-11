class_name Fight
extends RefCounted
## Two boards hitting each other. Every word strikes the other board's health
## on its own timer, and its letters' shapes add to the strike: sharp letters
## hit harder, long ones freeze one of the other side's words for a moment,
## round ones shield your board, loops heal it, Q makes the word quicker.
## Letters in no word strike on their own for a little plain damage.
## Condensed: a letter spelled from a word strikes as that whole word, as well
## as in any words it makes on the board.

const EVERY := 3.0  # seconds between a word's strikes
const CORE := 60.0  # each board's health
const SHIELD_MAX := 20.0
const LIMIT := 90.0  # after this, the board with more health left wins

var boards: Array[Board] = []
var core := [CORE, CORE]
var shield := [0.0, 0.0]
var strikers: Array = [[], []]
var timers: Array = [{}, {}]  # striker key -> seconds to its next strike
var frozen: Array = [{}, {}]  # striker key -> seconds it stays frozen
var shots: Array = []  # {side, from: Vector2i, t}
var fired: Array = [{}, {}]  # cell -> time since it struck
var struck: Array = [{}, {}]  # striker key -> time since it struck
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
		strikers[s] = list(boards[s])
		for k in strikers[s]:
			timers[s][k["key"]] = k["every"] * rng.randf_range(0.4, 1.0)


## Who strikes on a board, and with what: [{key, cells, dmg, every, freeze,
## guard, heal}]. A letter counts for every word it's in, across each of its
## lines (a line's own letters are already one word: HIS, not HI and HIS).
static func list(b: Board) -> Array:
	var out := []
	var ws := b.words()
	var best := Board.longest(ws)
	for w in ws:
		out.append(_striker(key_of(w), w["text"], w["cells"]))
	for p in b.cells:
		if b.source.has(p):
			out.append(_striker("tile%s" % p, b.source[p], [p]))
			continue
		if best.has(p) or Board.is_bend(b.cells[p]):
			continue
		out.append({"key": "loose%s" % p, "cells": [p], "dmg": Letters.TIER[b.cells[p]] * Letters.LOOSE,
			"every": EVERY, "freeze": 0.0, "guard": 0.0, "heal": 0.0})
	return out


## A word striking: its letters' hits, times its length bonus, and their shapes.
static func _striker(key: String, text: String, cells: Array) -> Dictionary:
	var k := {"key": key, "text": text, "cells": cells,
		"dmg": 0.0, "every": EVERY, "freeze": 0.0, "guard": 0.0, "heal": 0.0}
	for l in text:
		k["dmg"] += Letters.hit(l)
		match Letters.SHAPE[l]:
			"long":
				k["freeze"] += Letters.FREEZE
			"round":
				k["guard"] += Letters.GUARD
			"loop":
				k["heal"] += Letters.HEAL
			"q":
				k["every"] = EVERY * 0.5
	k["dmg"] *= Letters.length_bonus(text.length())
	return k


## A word's name, the same in a fight and out of one.
static func key_of(w: Dictionary) -> String:
	return "%s%s%s" % [w["text"], w["cells"][0], w["across"]]


func step(dt: float) -> void:
	for s in 2:
		for p in fired[s]:
			fired[s][p] += dt
		for key in struck[s]:
			struck[s][key] += dt
		core_hurt[s] += dt
	for sh in shots.duplicate():
		sh["t"] += dt
		if sh["t"] > 0.35:
			shots.erase(sh)
	if winner >= 0:
		return
	t += dt
	for s in 2:
		for k in strikers[s]:
			var key: String = k["key"]
			if frozen[s].get(key, 0.0) > 0.0:
				frozen[s][key] -= dt
				continue
			timers[s][key] -= dt
			if timers[s][key] <= 0.0:
				timers[s][key] += k["every"]
				_strike(s, k)
	for s in 2:
		if core[s] <= 0.0:
			winner = 1 - s
			return
	if t >= LIMIT:
		winner = 0 if core[0] > core[1] else 1


func _strike(s: int, k: Dictionary) -> void:
	var e := 1 - s
	for p in k["cells"]:
		fired[s][p] = 0.0
	struck[s][k["key"]] = 0.0
	shots.append({"side": s, "from": k["cells"][k["cells"].size() / 2], "t": 0.0})
	var dmg: float = k["dmg"]
	var blocked := minf(shield[e], dmg)
	shield[e] -= blocked
	core[e] -= dmg - blocked
	core_hurt[e] = 0.0
	shield[s] = minf(SHIELD_MAX, shield[s] + k["guard"])
	core[s] = minf(CORE, core[s] + k["heal"])
	if k["freeze"] > 0.0 and not strikers[e].is_empty():
		var target: Dictionary = strikers[e][rng.randi() % strikers[e].size()]
		frozen[e][target["key"]] = frozen[e].get(target["key"], 0.0) + k["freeze"]


func is_frozen(s: int, p: Vector2i) -> bool:
	for k in strikers[s]:
		if frozen[s].get(k["key"], 0.0) > 0.0 and p in k["cells"]:
			return true
	return false


func play_out() -> int:
	while winner < 0:
		step(1.0 / 30.0)
	return winner
