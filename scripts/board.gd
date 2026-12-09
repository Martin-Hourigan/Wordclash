class_name Board
extends RefCounted
## A grid of letters. Words read left to right along rows and top to bottom
## down columns, as on a word-tile board. A run of letters that isn't a word
## leaves its letters loose. Column cols-1 faces the enemy.

const MAX_SIZE := 9

var cols := 5
var rows := 5
var cells := {}  # Vector2i(col, row) -> letter


func _init(c := 5, r := 5) -> void:
	cols = c
	rows = r


func copy() -> Board:
	var b := Board.new(cols, rows)
	b.cells = cells.duplicate()
	return b


func inside(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < cols and p.y < rows


func place(p: Vector2i, l: String) -> bool:
	if not inside(p) or cells.has(p):
		return false
	cells[p] = l
	return true


## A column added at the back, or a row at the bottom.
func grow(column: bool) -> bool:
	if column:
		if cols >= MAX_SIZE:
			return false
		var moved := {}
		for p in cells:
			moved[p + Vector2i(1, 0)] = cells[p]
		cells = moved
		cols += 1
	else:
		if rows >= MAX_SIZE:
			return false
		rows += 1
	return true


## Every word on the board: [{text, cells: Array of Vector2i, across: bool}].
func words() -> Array:
	var out := []
	for across in [true, false]:
		var lines := rows if across else cols
		var span := cols if across else rows
		for a in lines:
			var run: Array = []
			for b in span + 1:
				var p := Vector2i(b, a) if across else Vector2i(a, b)
				if b < span and cells.has(p):
					run.append(p)
					continue
				if run.size() >= Letters.MIN_LEN:
					var text := ""
					for q in run:
						text += cells[q]
					if Letters.is_word(text):
						out.append({"text": text, "cells": run.duplicate(), "across": across})
				run.clear()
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
