class_name Rival
extends RefCounted
## The enemy, playing the way you do: the same gold, its own shop and rack,
## and a board that starts empty. Each round it buys letters and places the
## best word it can make, across or down, crossing its own letters if that
## helps. Its front is its left-hand column, so its words start there.
## Condensed: it spells its best words from a free rack and puts each first
## letter where the board hits hardest.

const MOST_WORDS := 4  # words it places in one round at most
const ADJECTIVES := [
	"SWIFT", "GRIM", "BRAVE", "SLY", "QUIET", "WILD", "GOLDEN", "RUSTY", "HOLLOW", "BRIGHT",
	"CRIMSON", "GENTLE", "FERAL", "SOLEMN", "NIMBLE", "STORMY", "MOSSY", "WEARY", "CLEVER", "ANCIENT",
	"FROSTY", "DUSTY", "SILVER", "MIGHTY", "LUCKY", "GLOOMY", "JOLLY", "PALE", "SAVAGE", "TINY",
]
const NOUNS := [
	"OTTER", "FALCON", "BADGER", "RAVEN", "WOLF", "HERON", "TOAD", "MOTH", "STAG", "VIPER",
	"LANTERN", "ANVIL", "THISTLE", "BARON", "HERMIT", "PILGRIM", "WIDOW", "SCRIBE", "TINKER", "JESTER",
	"BEETLE", "MAGPIE", "BOULDER", "COMET", "ACORN", "GOBLIN", "SQUIRE", "WARDEN", "FERRET", "QUILL",
]

var name := ""
var lives := Run.LIVES
var last_foe := -3  # who it fought last: a rival's index, -1 you, -2 a ghost
var gold := Run.START_GOLD
var rack: Array[String] = []
var board := Board.new()
var grown := 0
var grow_off := 0
var condensed := false
var rng := RandomNumberGenerator.new()


func _init(seed_value := -1, hex := false, is_condensed := false) -> void:
	condensed = is_condensed
	board = Board.new(Run.CONDENSED_SIZE, Run.CONDENSED_SIZE, hex, Run.CONDENSED_RING) if condensed else Board.new(5, 5, hex)
	if condensed:
		gold = 0
	if seed_value >= 0:
		rng.seed = seed_value + 7919
	else:
		rng.randomize()


## One round of shopping and spelling.
func turn() -> void:
	if condensed:
		_spell_turn()
	else:
		for pass_no in 2:
			_shop()
			for i in MOST_WORDS:
				if not _place_best():
					break
	# Out of room: a bigger board, if it can afford one.
	var cost := Run.grow_price(grown, grow_off)
	if not condensed and board.cells.size() >= board.capacity() / 2 and gold >= cost and board.grow():
		gold -= cost
		grown += 1
		grow_off = 0


func alive() -> bool:
	return lives > 0


func result(won: bool) -> void:
	gold += Run.CONDENSED_GOLD if condensed else (Run.WIN_GOLD if won else Run.LOSE_GOLD)
	grow_off += 1


## Condensed: fills the rack, spells its best words (one free reroll if it has
## none), each first letter where the board hits hardest.
func _spell_turn() -> void:
	while rack.size() < Run.CONDENSED_RACK:
		rack.append(Letters.draw(rng))
	var free := true
	for i in MOST_WORDS:
		var w := _best_from_rack()
		if w == "" and free:
			free = false
			for k in rack.size():
				rack[k] = Letters.draw(rng)
			w = _best_from_rack()
		if w == "":
			return
		var best := Vector2i(-99, -99)
		var most := -1.0
		for p in board.all_spaces():
			if board.cells.has(p):
				continue
			var trial := board.copy()
			trial.cells[p] = w[0]
			trial.source[p] = w
			var total := 0.0
			for k in Fight.list(trial):
				total += k["dmg"]
			if total > most:
				most = total
				best = p
		if most < 0.0:
			return
		board.cells[best] = w[0]
		board.source[best] = w
		for l in w:
			rack.erase(l)


## The hardest-hitting word its rack can spell, or "".
func _best_from_rack() -> String:
	var have := _counts("".join(PackedStringArray(rack)))
	var rack_mask := Letters.mask_of("".join(PackedStringArray(rack)))
	var best := ""
	var most := 0.0
	for e in Letters.entries():
		var w: String = e[0]
		if w.length() > rack.size() or e[1] & ~rack_mask != 0:
			continue
		var need := _counts(w)
		var ok := true
		for i in 26:
			if need[i] > have[i]:
				ok = false
				break
		if not ok:
			continue
		var score := 0.0
		for l in w:
			score += Letters.hit(l)
		score *= Letters.length_bonus(w.length())
		if score > most:
			most = score
			best = w
	return best


## Buys from a fresh shop: vowels first if it's short of them, then the cheaper
## letters.
func _shop() -> void:
	var shop: Array[String] = []
	for i in Run.SHOP_SIZE:
		shop.append(Letters.draw(rng))
	var vowels := 0
	for l in rack:
		if l in "AEIOU":
			vowels += 1
	shop.sort_custom(func(a, b):
		var va: bool = a in "AEIOU" and vowels < 2
		var vb: bool = b in "AEIOU" and vowels < 2
		if va != vb:
			return va
		return Letters.price(a) < Letters.price(b))
	for l in shop:
		if rack.size() >= Run.RACK:
			break
		if gold >= Letters.price(l):
			gold -= Letters.price(l)
			rack.append(l)
			if l in "AEIOU":
				vowels += 1


func _counts(letters: String) -> PackedInt32Array:
	var c := PackedInt32Array()
	c.resize(26)
	for i in letters.length():
		c[letters.unicode_at(i) - 65] += 1
	return c


## Finds the best word it can place and places it. False if there's none.
func _place_best() -> bool:
	if rack.is_empty():
		return false
	var have := _counts("".join(PackedStringArray(rack)))
	var rack_mask := Letters.mask_of("".join(PackedStringArray(rack)))
	var on_board := Letters.mask_of("".join(PackedStringArray(board.cells.values())))
	var longest := board.span()
	var found := []
	for e in Letters.entries():
		var w: String = e[0]
		if w.length() > longest or w.length() > rack.size() + 1:
			continue
		var extra: int = e[1] & ~rack_mask
		if extra != 0 and (extra & (extra - 1) != 0 or extra & on_board == 0):
			continue
		# At most one letter short, to be borrowed from the board.
		var need := _counts(w)
		var short := 0
		for i in 26:
			short += maxi(0, need[i] - have[i])
		if short > 1:
			continue
		var score := 0.0
		for l in w:
			score += Letters.hit(l)
		found.append([score * Letters.length_bonus(w.length()), w, short])
	found.sort_custom(func(a, b): return a[0] > b[0])
	for f in found.slice(0, 60):
		if _try(f[1]):
			return true
	return false


## Tries every spot for a word: through each of its own letters it shares,
## or fresh from the front column (or the top row, for the other lines).
## Takes the first spot that works.
func _try(w: String) -> bool:
	var spots := []
	var ax := board.axes()
	for p in board.cells:
		for i in w.length():
			if w[i] == board.cells[p]:
				for a in ax:
					spots.append([board.step(p, a, -i), a])
	if board.hex:
		# Hexes: anywhere, any line.
		var all := board.all_spaces()
		_shuffle(all)
		for p in all.slice(0, 20):
			spots.append([p, ax[rng.randi() % ax.size()]])
	else:
		var rows := range(board.rows)
		_shuffle(rows)
		for y in rows:
			spots.append([Vector2i(0, y), ax[0]])
		for x in mini(2, board.cols):
			for y in board.rows:
				spots.append([Vector2i(x, y), ax[1]])
	for s in spots:
		if _fits(w, s[0], s[1]):
			return true
	return false


func _shuffle(a: Array) -> void:
	for k in range(a.size() - 1, 0, -1):
		var j := rng.randi() % (k + 1)
		var t: Variant = a[k]
		a[k] = a[j]
		a[j] = t


func _fits(w: String, at: Vector2i, axis: Vector2i) -> bool:
	for i in w.length():
		var p := board.step(at, axis, i)
		if not board.inside(p) or (board.cells.has(p) and board.cells[p] != w[i]):
			return false
	var trial := board.copy()
	var used: Array[String] = []
	for i in w.length():
		var p := board.step(at, axis, i)
		if not trial.cells.has(p):
			trial.cells[p] = w[i]
			used.append(w[i])
	if used.is_empty():
		return false
	var left := rack.duplicate()
	for l in used:
		var k := left.find(l)
		if k < 0:
			return false
		left.remove_at(k)
	if not Run.clean(trial):
		return false
	board = trial
	rack = left
	return true
