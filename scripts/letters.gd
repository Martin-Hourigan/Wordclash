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
## By the shape of the capital letter, for the rarer letters; the common ones
## are plain (damage only).
## sharp (pointed): hits twice as hard.
## long (straight strokes): freezes one of the other side's words for a moment.
## round: shields your board.
## loop (a loop on a stem): heals your board.
## Q: its word strikes twice as often.
const SHAPE := {
	"A": "plain", "E": "plain", "I": "plain", "O": "plain", "U": "plain",
	"L": "plain", "N": "plain", "R": "plain", "S": "plain", "T": "plain",
	"K": "sharp", "M": "sharp", "V": "sharp", "W": "sharp", "X": "sharp", "Y": "sharp", "Z": "sharp",
	"F": "long", "H": "long", "J": "long",
	"C": "round", "G": "round",
	"B": "loop", "D": "loop", "P": "loop",
	"Q": "q",
}
const FREEZE := 0.75  # seconds a long letter holds up an enemy word, each strike
const GUARD := 2.0  # shield a round letter adds, each strike
const HEAL := 1.5  # health a loop letter gives back, each strike
const LOOSE := 0.5  # a letter in no word hits this times its tier, plain
const MIN_LEN := 2
const BEND_PRICE := 2  # a bend tile (hexes only)
const BEND_CHANCE := 0.0  # each shop slot on hexes is a bend this often (off for now; was 0.1)

static var _words := {}
static var _by_len := {}
static var _entries := []  # [common word, mask of its letters]


## Damage multiplier for a word of n letters: each letter past three adds
## 0.1 more than the one before (x1.2, x1.5, x1.9, x2.4, x3.0...).
static func length_bonus(n: int) -> float:
	if n <= 2:
		return 0.75
	var m := n - 3
	return 1.0 + 0.2 * m + 0.05 * m * (m - 1)


static func price(l: String) -> int:
	return BEND_PRICE if l.length() == 2 else TIER[l]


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


## The common words with their letter masks, for rivals finding words a rack
## can make (they spell everyday words, not every word in the list).
static func entries() -> Array:
	if _entries.is_empty():
		_load()
		var f := FileAccess.open("res://data/common.txt", FileAccess.READ)
		for w in f.get_as_text().split("
", false):
			w = w.strip_edges()
			if _words.has(w):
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
