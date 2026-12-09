class_name Letters
extends RefCounted
## Letters: price, power, what their shape does, and the word list.
## Capitals only. Every number here is a placeholder.

## Rarity: price in gold, and how hard the letter hits.
const TIER := {
	"A": 1, "E": 1, "I": 1, "O": 1, "U": 1, "L": 1, "N": 1, "R": 1, "S": 1, "T": 1,
	"B": 2, "C": 2, "D": 2, "G": 2, "H": 2, "M": 2, "P": 2,
	"F": 3, "K": 3, "V": 3, "W": 3, "Y": 3,
	"J": 4, "Q": 4, "X": 4, "Z": 4,
}
## How many of each letter are in the bag the shop draws from.
const BAG := {
	"A": 9, "B": 2, "C": 2, "D": 4, "E": 12, "F": 2, "G": 3, "H": 3, "I": 8, "J": 1,
	"K": 1, "L": 4, "M": 2, "N": 6, "O": 8, "P": 2, "Q": 1, "R": 6, "S": 5, "T": 6,
	"U": 4, "V": 2, "W": 2, "X": 1, "Y": 2, "Z": 1,
}
## By the shape of the capital letter.
## sharp (pointed): hits twice as hard.
## long (straight strokes): its word's hit goes through to the letter behind.
## round: its word's letters take less damage.
## loop (a loop on a stem): twice the health.
## Q: its word strikes twice as often.
const SHAPE := {
	"A": "sharp", "K": "sharp", "M": "sharp", "N": "sharp", "V": "sharp",
	"W": "sharp", "X": "sharp", "Y": "sharp", "Z": "sharp",
	"E": "long", "F": "long", "H": "long", "I": "long", "J": "long", "L": "long", "T": "long",
	"C": "round", "G": "round", "O": "round", "S": "round", "U": "round",
	"B": "loop", "D": "loop", "P": "loop", "R": "loop",
	"Q": "q",
}
const HP := 8.0  # a letter's health: this plus PER_TIER a tier
const HP_PER_TIER := 4.0
const GUARD := 2.0  # damage a round letter takes off each hit on its word
const LOOSE := 0.5  # a letter in no word hits this hard
const MIN_LEN := 2

static var _words := {}
static var _by_len := {}
static var _entries := []  # [word, mask of its letters]


## Damage multiplier for a word of n letters.
static func length_bonus(n: int) -> float:
	if n <= 2:
		return 0.75
	return 1.0 + 0.2 * (n - 3)


static func price(l: String) -> int:
	return TIER[l]


static func hp(l: String) -> float:
	var h: float = HP + HP_PER_TIER * TIER[l]
	return h * 2.0 if SHAPE[l] == "loop" else h


static func hit(l: String) -> float:
	var h: float = TIER[l]
	return h * 2.0 if SHAPE[l] == "sharp" else h


static func _load() -> void:
	if not _words.is_empty():
		return
	var f := FileAccess.open("res://data/words.txt", FileAccess.READ)
	for w in f.get_as_text().split("\n", false):
		w = w.strip_edges()
		_words[w] = true
		if not _by_len.has(w.length()):
			_by_len[w.length()] = []
		_by_len[w.length()].append(w)


static func is_word(w: String) -> bool:
	_load()
	return w.length() >= MIN_LEN and _words.has(w)


static func random_word(n: int, rng: RandomNumberGenerator) -> String:
	_load()
	var list: Array = _by_len[n]
	return list[rng.randi() % list.size()]


## Which letters a string has, one bit each.
static func mask_of(w: String) -> int:
	var m := 0
	for i in w.length():
		m |= 1 << (w.unicode_at(i) - 65)
	return m


## Every word with its letter mask, for finding words a rack can make.
static func entries() -> Array:
	if _entries.is_empty():
		_load()
		for w in _words:
			_entries.append([w, mask_of(w)])
	return _entries


## A random letter, as often as it's in the bag.
static func draw(rng: RandomNumberGenerator) -> String:
	var total := 0
	for l in BAG:
		total += BAG[l]
	var r := rng.randi() % total
	for l in BAG:
		r -= BAG[l]
		if r < 0:
			return l
	return "E"
