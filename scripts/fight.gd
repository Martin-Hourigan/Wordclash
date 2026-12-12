class_name Fight
extends RefCounted
## Two boards hitting each other. Every word strikes the other board's health
## on its own timer, and its letters add their effects (Letters.KIND). A board's
## defence is the letters in all its words: it cuts every hit by a share.
## What's left comes off its shield first, then its health. Pierce skips the
## defence, poison skips both.
## Letters in no word strike on their own for a little plain damage.
## Condensed: a letter spelled from a word strikes as that whole word, as well
## as in any words it makes on the board.

const EVERY := 3.0  # seconds between a word's strikes
const CORE := 60.0  # each board's health
const SHIELD_MAX := 60.0
const DEFENCE_HALF := 10.0  # this much defence halves damage, twice it leaves a third...
const POISON_TIME := 6.0  # seconds a dose of poison takes to do its damage
const LIMIT := 90.0  # after this, the board with more health left wins

var boards: Array[Board] = []
var core := [CORE, CORE]
var shield := [0.0, 0.0]
var defence := [0, 0]
var poison: Array = [[], []]  # doses in each board: [damage a second, seconds left]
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
		defence[s] = defence_of(strikers[s])
		for k in strikers[s]:
			timers[s][k["key"]] = k["every"] * rng.randf_range(0.4, 1.0)


## Every letter in every word: the spelled ones and the ones on the board.
static func defence_of(striking: Array) -> int:
	var n := 0
	for k in striking:
		n += (k.get("text", "") as String).length()
	return n


## The share of damage that gets through a defence.
static func through(d: float) -> float:
	return DEFENCE_HALF / (DEFENCE_HALF + d)


## Poison still to come for a board.
func poison_left(s: int) -> float:
	var sum := 0.0
	for d in poison[s]:
		sum += d[0] * d[1]
	return sum


## Who strikes on a board, and with what: [{key, cells, dmg, pierce (the part
## of dmg that pierces), every, poison, freeze, shield, heal}]. A letter counts for every word it's in, across each of its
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
			"pierce": 0.0, "every": EVERY, "poison": 0.0, "freeze": 0.0, "shield": 0.0, "heal": 0.0})
	return out


## A word striking: its letters' hits, times its length bonus, and their
## effects. The first letter's effect gets the length bonus too, and letters of
## the same kind boost each other.
static func _striker(key: String, text: String, cells: Array) -> Dictionary:
	var k := {"key": key, "text": text, "cells": cells, "dmg": 0.0, "pierce": 0.0,
		"every": EVERY, "poison": 0.0, "freeze": 0.0, "shield": 0.0, "heal": 0.0}
	var long := Letters.length_bonus(text.length())
	var many := {}
	for l in text:
		many[Letters.KIND[l]] = many.get(Letters.KIND[l], 0) + 1
	for i in text.length():
		var l := text[i]
		var kind: String = Letters.KIND[l]
		var same: float = 1.0 + Letters.SAME * (many[kind] - 1)
		var hit := Letters.hit(l) * long
		if kind == "pierce" or kind == "double":
			hit *= same
		k["dmg"] += hit
		if kind == "pierce":
			k["pierce"] += hit
		elif kind == "quick":
			k["every"] = EVERY * 0.5
		elif Letters.EFFECT.has(kind):
			k[kind] += Letters.EFFECT[kind] * Letters.TIER[l] * same * (maxf(1.0, long) if i == 0 else 1.0)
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
		for d in poison[s].duplicate():
			core[s] -= d[0] * minf(dt, d[1])
			d[1] -= dt
			if d[1] <= 0.0:
				poison[s].erase(d)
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
	var cut := through(defence[e])
	var dmg: float = (k["dmg"] - k["pierce"]) * cut + k["pierce"]
	if k["poison"] > 0.0:
		poison[e].append([k["poison"] / POISON_TIME, POISON_TIME])
	var blocked := minf(shield[e], dmg)
	shield[e] -= blocked
	core[e] -= dmg - blocked
	core_hurt[e] = 0.0
	shield[s] = minf(SHIELD_MAX, shield[s] + k["shield"])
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
