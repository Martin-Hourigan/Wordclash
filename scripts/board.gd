class_name Board
extends RefCounted
## A grid of letters. Words read left to right along rows and top to bottom
## down columns, as on a word-tile board. A run of letters that isn't a word
## counts the words inside it (YGO: a loose Y, then GO); the rest are loose.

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
					for seg in split(text):
						out.append({"text": text.substr(seg.x, seg.y), "cells": run.slice(seg.x, seg.x + seg.y), "across": across})
				run.clear()
	return out


## The words inside a run, as [start, length]: as many letters in words as
## possible, in as few words as possible. The whole run, if it's a word.
static func split(text: String) -> Array[Vector2i]:
	var n := text.length()
	var score: Array[int] = []  # best from here on: letters in words x 10 - words
	var pick: Array[int] = []  # the word's length starting here, or 0 to skip a letter
	score.resize(n + 1)
	pick.resize(n + 1)
	for i in range(n - 1, -1, -1):
		score[i] = score[i + 1]
		for j in range(n, i + Letters.MIN_LEN - 1, -1):
			var s := (j - i) * 10 - 1 + score[j]
			if s > score[i] and Letters.is_word(text.substr(i, j - i)):
				score[i] = s
				pick[i] = j - i
	var out: Array[Vector2i] = []
	var k := 0
	while k < n:
		if pick[k] > 0:
			out.append(Vector2i(k, pick[k]))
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
