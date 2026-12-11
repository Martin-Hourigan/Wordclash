class_name Board
extends RefCounted
## A grid of letters. Words read along rows and down columns, either way; a
## run of letters is one word however it reads. A run of letters that isn't a word
## counts the words inside it (YGO: a loose Y, then GO); the rest are loose.
## Boards grow clockwise. Squares: a row on top, a column at the right, a row
## at the bottom, a column at the left, and round again. A hex board: a hexagon
## of hexes (axial coordinates, the middle at 0,0) that grows round the next
## ring two edges at a time, clockwise from the top edge: the first piece
## leaves out its end corners, the last one closes the ring, so no hex ever
## has only two neighbours. Words run along three lines,
## read either way; a line of letters is one word however it reads (a
## palindrome counts once).
## Bends (hexes only) have no letter: a word runs into one through one of its
## two sides and carries on out of the other. Sharp bends join neighbouring
## sides, wide bends sides one apart. A bend is "S" or "W" and its turn, 0-5:
## it joins side turn and side turn+1 (sharp) or turn+2 (wide).

const MAX_SIZE := 9
const HEX_RING := 2  # a hex board starts this many rings out from the middle
const HEX_MAX_RING := 4
const SQUARE_AXES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1)]
## Hex lines, in axial steps: across, down-right, down-left.
const HEX_AXES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1)]
## Every way out of a square, in order round it; on hexes, side d faces d.
const SQUARE_DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
const HEX_DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, -1)]

var cols := 5
var rows := 5
var hex := false
var spaces := {}  # hexes: the board's spaces
var ring := HEX_RING  # hexes: the last full ring
var sides := 0  # hexes: pieces of the next ring added so far; squares: times grown
var cells := {}  # square (col, row) or hex (axial) -> letter
var source := {}  # condensed: square -> the word its letter was spelled from


func _init(c := 5, r := 5, is_hex := false, hex_ring := HEX_RING) -> void:
	cols = c
	rows = r
	hex = is_hex
	if hex:
		ring = hex_ring
		for q in range(-ring, ring + 1):
			for s in range(-ring, ring + 1):
				if distance(Vector2i(q, s)) <= ring:
					spaces[Vector2i(q, s)] = true


static func distance(p: Vector2i) -> int:
	return (absi(p.x) + absi(p.y) + absi(p.x + p.y)) / 2


func copy() -> Board:
	var b := Board.new(cols, rows, hex)
	b.cells = cells.duplicate()
	b.source = source.duplicate()
	b.spaces = spaces.duplicate()
	b.ring = ring
	b.sides = sides
	return b


func axes() -> Array[Vector2i]:
	return HEX_AXES if hex else SQUARE_AXES


## Every square on the board.
func all_spaces() -> Array:
	if hex:
		return spaces.keys()
	var out := []
	for y in rows:
		for x in cols:
			out.append(Vector2i(x, y))
	return out


## How many squares the board has.
func capacity() -> int:
	return spaces.size() if hex else cols * rows


## The longest a straight word could be.
func span() -> int:
	return 2 * ring + 2 if hex else maxi(cols, rows)


## The square n steps from p along an axis.
func step(p: Vector2i, axis: Vector2i, n := 1) -> Vector2i:
	return p + axis * n


## Every line across the board: [axis index, squares in order].
func lines() -> Array:
	var out := []
	var ax := axes()
	for k in ax.size():
		for start in all_spaces():
			var p: Vector2i = start
			if inside(step(p, ax[k], -1)):
				continue
			var line: Array[Vector2i] = []
			while inside(p):
				line.append(p)
				p = step(p, ax[k])
			out.append([k, line])
	return out


func inside(p: Vector2i) -> bool:
	if hex:
		return spaces.has(p)
	return p.x >= 0 and p.y >= 0 and p.x < cols and p.y < rows


func place(p: Vector2i, l: String) -> bool:
	if not inside(p) or cells.has(p):
		return false
	cells[p] = l
	return true


func can_grow() -> bool:
	return ring < HEX_MAX_RING if hex else (rows if sides % 2 == 0 else cols) < MAX_SIZE


## How far the letters move when the board next grows (squares on the top or left).
func grow_shift() -> Vector2i:
	if hex:
		return Vector2i.ZERO
	return [Vector2i(0, 1), Vector2i.ZERO, Vector2i.ZERO, Vector2i(1, 0)][sides % 4]


## The next ring out, clockwise from the top edge's left corner.
func _next_ring() -> Array[Vector2i]:
	var n := ring + 1
	var out: Array[Vector2i] = []
	var p := Vector2i(0, -n)
	for d in HEX_DIRS:
		for j in n:
			out.append(p)
			p += d
	return out


## The next piece clockwise: on squares a side, on hexes a piece of the next ring.
func grow() -> bool:
	if not can_grow():
		return false
	if hex:
		var n := ring + 1
		var around := _next_ring()
		var piece: Array[Vector2i] = around.slice(maxi(1, sides * 2 * n), sides * 2 * n + 2 * n)
		if sides == 2:
			piece.append(around[0])
		for p in piece:
			spaces[p] = true
		sides += 1
		if sides == 3:
			ring += 1
			sides = 0
		return true
	var shift := grow_shift()
	if shift != Vector2i.ZERO:
		var moved := {}
		for p in cells:
			moved[p + shift] = cells[p]
		cells = moved
		var from := {}
		for p in source:
			from[p + shift] = source[p]
		source = from
	if sides % 2 == 0:
		rows += 1
	else:
		cols += 1
	sides += 1
	return true


static func is_bend(s: String) -> bool:
	return s.length() == 2


## The two sides a bend joins.
static func bend_sides(s: String) -> Vector2i:
	var t := int(s[1])
	return Vector2i(t, (t + (1 if s[0] == "S" else 2)) % 6)


## The same bend turned one side round.
static func turned(s: String) -> String:
	return s[0] + str((int(s[1]) + 1) % 6)


func dirs() -> Array[Vector2i]:
	return HEX_DIRS if hex else SQUARE_DIRS


## The letters in groups that touch, biggest group first.
func clumps() -> Array:
	var out := []
	var seen := {}
	for p in cells:
		if seen.has(p):
			continue
		var group: Array[Vector2i] = []
		var todo: Array[Vector2i] = [p]
		seen[p] = true
		while not todo.is_empty():
			var q: Vector2i = todo.pop_back()
			group.append(q)
			for d in dirs():
				if cells.has(q + d) and not seen.has(q + d):
					seen[q + d] = true
					todo.append(q + d)
		out.append(group)
	out.sort_custom(func(a, b): return a.size() > b.size())
	return out


## One step on from p going way d: [the square, the way on from it], or []
## if there's no letter there, or a bend that doesn't take a word from that side.
func _next(p: Vector2i, d: int) -> Array:
	var q := step(p, dirs()[d])
	if not cells.has(q):
		return []
	if not is_bend(cells[q]):
		return [q, d]
	var side := (d + dirs().size() / 2) % dirs().size()
	var s := bend_sides(cells[q])
	if side == s.x:
		return [q, s.y]
	if side == s.y:
		return [q, s.x]
	return []


## The squares from p going way d, through any bends, to the last letter.
func _walk(p: Vector2i, d: int) -> Array[Vector2i]:
	var path: Array[Vector2i] = [p]
	var at := [p, d]
	while path.size() <= cells.size():
		at = _next(at[0], at[1])
		if at.is_empty():
			break
		path.append(at[0])
	while path.size() > 1 and is_bend(cells[path[-1]]):
		path.pop_back()
	return path


## Every word on the board: [{text, cells: its letters in reading order,
## path: the same with any bends between them, across: which way it starts}].
func words() -> Array:
	var out := []
	var n := dirs().size()
	for p in cells:
		if is_bend(cells[p]):
			continue
		for d in n:
			# Only from a word's end, and each run of letters once: straight
			# runs from their start, ones through bends from the end that sorts first.
			if _walk(p, (d + n / 2) % n).size() > 1:
				continue
			var path := _walk(p, d)
			var letters: Array[int] = []  # where each letter is in the path
			var bent := false
			for i in path.size():
				if is_bend(cells[path[i]]):
					bent = true
				else:
					letters.append(i)
			if letters.size() < Letters.MIN_LEN:
				continue
			if (not bent and d >= n / 2) or (bent and str(path[0]) > str(path[-1])):
				continue
			var text := ""
			for i in letters:
				text += cells[path[i]]
			for seg in split(text, true):
				var t := text.substr(seg.x, seg.y)
				var c: Array = []
				for i in letters.slice(seg.x, seg.x + seg.y):
					c.append(path[i])
				var way := path.slice(letters[seg.x], letters[seg.x + seg.y - 1] + 1)
				if seg.z == 1:
					t = backwards(t)
					c.reverse()
					way.reverse()
				out.append({"text": t, "cells": c, "path": way, "across": d})
	return out


static func backwards(s: String) -> String:
	var out := ""
	for i in range(s.length() - 1, -1, -1):
		out += s[i]
	return out


## A stretch of a run that's a word: forwards (0), or only backwards (1).
static func _reads(t: String, either_way: bool) -> int:
	if Letters.is_word(t):
		return 0
	if either_way and Letters.is_word(backwards(t)):
		return 1
	return -1


## The words inside a run, as [start, length, backwards]: as many letters in
## words as possible, in as few words as possible. The whole run, if it's a word.
static func split(text: String, either_way := false) -> Array[Vector3i]:
	var n := text.length()
	var score: Array[int] = []  # best from here on: letters in words x 10 - words
	var pick: Array[int] = []  # the word's length starting here, or 0 to skip a letter
	score.resize(n + 1)
	pick.resize(n + 1)
	for i in range(n - 1, -1, -1):
		score[i] = score[i + 1]
		for j in range(n, i + Letters.MIN_LEN - 1, -1):
			var s := (j - i) * 10 - 1 + score[j]
			if s > score[i] and _reads(text.substr(i, j - i), either_way) >= 0:
				score[i] = s
				pick[i] = j - i
	var out: Array[Vector3i] = []
	var k := 0
	while k < n:
		if pick[k] > 0:
			out.append(Vector3i(k, pick[k], _reads(text.substr(k, pick[k]), either_way)))
			k += pick[k]
		else:
			k += 1
	return out


## For each letter in a word, the index of the longest word it's in. A letter
## only counts towards that one word's hit.
static func longest(ws: Array) -> Dictionary:
	var best := {}
	for i in ws.size():
		for p in ws[i]["cells"]:
			if not best.has(p) or ws[best[p]]["text"].length() < ws[i]["text"].length():
				best[p] = i
	return best
