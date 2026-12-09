class_name Run
extends RefCounted
## One run: gold, lives, the stage, the shop, your rack, your board and the
## enemy's board. All numbers are placeholders.

const START_GOLD := 10
const LIVES := 3
const RACK := 7
const SHOP_SIZE := 6
const REROLL := 1
const WIN_GOLD := 10
const LOSE_GOLD := 8
const GROW := 5  # the first extra row or column; each one after costs GROW_STEP more
const GROW_STEP := 2

var gold := START_GOLD
var lives := LIVES
var stage := 1
var board := Board.new()
var rack: Array[String] = []
var shop: Array[String] = []  # "" = bought
var enemy: Board
var grown := 0
var rng := RandomNumberGenerator.new()


func _init(seed_value := -1) -> void:
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	restock()
	enemy = wave(stage)


func restock() -> void:
	shop.clear()
	for i in SHOP_SIZE:
		shop.append(Letters.draw(rng))


func buy(i: int) -> bool:
	if i < 0 or i >= shop.size() or shop[i] == "" or rack.size() >= RACK:
		return false
	var c := Letters.price(shop[i])
	if gold < c:
		return false
	gold -= c
	rack.append(shop[i])
	shop[i] = ""
	return true


func reroll() -> bool:
	if gold < REROLL:
		return false
	gold -= REROLL
	restock()
	return true


## Puts a rack letter on the board. Once placed, a letter stays put.
func place(i: int, p: Vector2i) -> bool:
	if i < 0 or i >= rack.size() or not board.place(p, rack[i]):
		return false
	rack.remove_at(i)
	return true


## Throws a letter away, from the board or the rack. No gold back.
func delete(p: Vector2i) -> void:
	board.cells.erase(p)


func delete_rack(i: int) -> void:
	if i >= 0 and i < rack.size():
		rack.remove_at(i)


func grow_cost() -> int:
	return GROW + GROW_STEP * grown


func grow(column: bool) -> bool:
	if gold < grow_cost() or not board.grow(column):
		return false
	gold -= grow_cost()
	grown += 1
	return true


## The enemy's board for a stage: real words, crossing where they can, bought
## with a budget that grows each stage. Its front is its left-hand column.
func wave(n: int) -> Board:
	var size := mini(Board.MAX_SIZE, 5 + (n - 1) / 3)
	var b := Board.new(size, size)
	var budget := 6 + n * 5
	for tries in 300:
		var w := Letters.random_word(rng.randi_range(2, mini(size, 2 + n)), rng)
		var across := rng.randf() < 0.6
		var at := Vector2i(rng.randi() % (size - (w.length() - 1 if across else 0)),
			rng.randi() % (size - (0 if across else w.length() - 1)))
		var trial := b.copy()
		var cost := 0
		var ok := true
		for i in w.length():
			var p := at + (Vector2i(i, 0) if across else Vector2i(0, i))
			if trial.cells.has(p):
				ok = ok and trial.cells[p] == w[i]
			else:
				trial.cells[p] = w[i]
				cost += Letters.price(w[i])
		if not ok or cost == 0 or cost > budget:
			continue
		# Every run of letters it makes has to be a word.
		var letters_in_words := {}
		for word in trial.words():
			for p in word["cells"]:
				letters_in_words[p] = true
		if letters_in_words.size() != trial.cells.size() or not _clean(trial):
			continue
		b = trial
		budget -= cost
	return b


## No run of two or more letters that isn't a word.
static func _clean(b: Board) -> bool:
	for across in [true, false]:
		for a in (b.rows if across else b.cols):
			var run := ""
			for i in (b.cols if across else b.rows) + 1:
				var p := Vector2i(i, a) if across else Vector2i(a, i)
				if b.cells.has(p):
					run += b.cells[p]
					continue
				if run.length() >= 2 and not Letters.is_word(run):
					return false
				run = ""
	return true


## After a fight: a win moves on a stage; a loss costs a life. Either way, gold
## and a fresh shop.
func result(won: bool) -> void:
	if won:
		stage += 1
		gold += WIN_GOLD
	else:
		lives -= 1
		gold += LOSE_GOLD
	restock()
	enemy = wave(stage)


func over() -> bool:
	return lives <= 0
