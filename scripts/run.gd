class_name Run
extends RefCounted
## One run: you and seven rivals, each building a board. Every round you fight
## one of them while the rest fight each other; you meet every rival still in
## before meeting one again, and never the same one twice running. A loss costs
## more lives the later the round. Last one standing wins.
## Condensed: no shop. Each round the rack fills up to seven free letters; you
## spell words from it, and each word puts only its first letter on the board,
## where it strikes as the whole word. One reroll a round is free. The board
## stays its starting size, and gold comes slowly: it only buys rerolls.
## All numbers are placeholders.

const START_GOLD := 10
const LIVES := 15
const RIVALS := 7
const MOST_LOST := 5  # a loss costs the round number in lives, up to this
const RACK := 7
const CONDENSED_RACK := 10  # condensed: the free rack tops back up to this
const RIVAL_RACK := 9  # condensed: the rivals' rack, a letter short of yours
const SHOP_SIZE := 6
const REROLL := 1
const WIN_GOLD := 8
const LOSE_GOLD := 6
const CONDENSED_GOLD := 1  # condensed: gold a round, win or lose (from 0); it only buys rerolls
const CONDENSED_SIZE := 7  # condensed: a 7x7 board, or a hexagon 7 hexes across
const CONDENSED_RING := 3
const GROW := 5  # the first +SIDE; each one after costs GROW_STEP more
const GROW_STEP := 2  # and every round it gets 1 cheaper, down to 0, until bought

var gold := START_GOLD
var lives := LIVES
var round_no := 1
var board := Board.new()
var rack: Array[String] = []
var fresh := {}  # squares filled since the shop opened: these can still move
var shop: Array[String] = []  # "" = bought
var rivals: Array[Rival] = []
var foe := 0  # the rival you fight next
var met: Array[int] = []  # rivals you've met since you last met them all
var ghost: Board  # the last board knocked out, for whoever's left without a fight
var lost := 0  # lives your last fight cost
var grown := 0
var grow_off := 0  # rounds since you last grew: that much off the price
var endless := false  # after a win, everyone comes back and the run goes on
var condensed := false
var free_reroll := true  # condensed: this round's free reroll is still there
var entered := ""  # condensed: a word entered, waiting to go on the board
var others: Thread  # the rest of the lobby's round, played while you fight
var lobby_rng := RandomNumberGenerator.new()
var enemy: Board:
	get:
		return rivals[foe].board
var rng := RandomNumberGenerator.new()


func _init(seed_value := -1, hex := false, is_condensed := false) -> void:
	condensed = is_condensed
	board = Board.new(CONDENSED_SIZE, CONDENSED_SIZE, hex, CONDENSED_RING) if condensed else Board.new(5, 5, hex)
	if condensed:
		gold = 0
	if seed_value >= 0:
		rng.seed = seed_value
		lobby_rng.seed = seed_value + 1
	else:
		rng.randomize()
		lobby_rng.randomize()
	restock()
	var names := {}
	for i in RIVALS:
		var rv := Rival.new(seed_value + i * 101 if seed_value >= 0 else -1, hex, condensed)
		while rv.name == "" or names.has(rv.name):
			rv.name = Rival.ADJECTIVES[rng.randi() % Rival.ADJECTIVES.size()] + " " + Rival.NOUNS[rng.randi() % Rival.NOUNS.size()]
		names[rv.name] = true
		rv.turn()
		rivals.append(rv)
	_next_foe()


## How many letters the rack holds.
func rack_size() -> int:
	return CONDENSED_RACK if condensed else RACK


func restock() -> void:
	shop.clear()
	if condensed:
		while rack.size() < CONDENSED_RACK:
			rack.append(Letters.draw(rng))
		free_reroll = true
		return
	for i in SHOP_SIZE:
		if board.hex and rng.randf() < Letters.BEND_CHANCE:
			shop.append(("S" if rng.randf() < 0.5 else "W") + "0")
		else:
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


## Buys a shop letter straight onto an empty square.
func buy_to(i: int, p: Vector2i) -> bool:
	if i < 0 or i >= shop.size() or shop[i] == "" or gold < Letters.price(shop[i]):
		return false
	if not board.place(p, shop[i]):
		return false
	gold -= Letters.price(shop[i])
	fresh[p] = true
	shop[i] = ""
	return true


func reroll_cost() -> int:
	return 0 if condensed and free_reroll else REROLL


## Condensed: new letters for the rack's, except the ones being spelled with (keep).
func reroll(keep: Array = []) -> bool:
	var cost := reroll_cost()
	if gold < cost:
		return false
	gold -= cost
	if not condensed:
		restock()
		return true
	free_reroll = false
	for i in rack.size():
		if not i in keep:
			rack[i] = Letters.draw(rng)
	return true


## Condensed: enters the word spelled with the rack letters at picks, in
## order; its letters leave the rack and it waits to go on the board.
func enter(picks: Array) -> bool:
	if entered != "":
		return false
	var w := ""
	for i in picks:
		w += rack[i]
	if not Letters.is_word(w):
		return false
	var gone := picks.duplicate()
	gone.sort()
	for k in range(gone.size() - 1, -1, -1):
		rack.remove_at(gone[k])
	entered = w
	return true


## Puts the entered word's first letter on an empty square.
func place_entered(p: Vector2i) -> bool:
	if entered == "" or not board.place(p, entered[0]):
		return false
	board.source[p] = entered
	fresh[p] = true
	entered = ""
	return true


## The entered word's letters back on the rack.
func unenter() -> void:
	for l in entered:
		rack.append(l)
	entered = ""


func spell(picks: Array, p: Vector2i) -> bool:
	return enter(picks) and place_entered(p)


## Puts a rack letter on the board. Once placed, a letter stays put.
func place(i: int, p: Vector2i) -> bool:
	if i < 0 or i >= rack.size() or not board.place(p, rack[i]):
		return false
	rack.remove_at(i)
	fresh[p] = true
	return true


## Moves a letter placed since the shop opened to an empty square.
func move(from: Vector2i, to: Vector2i) -> bool:
	if not fresh.has(from) or not board.place(to, board.cells[from]):
		return false
	board.cells.erase(from)
	if board.source.has(from):
		board.source[to] = board.source[from]
		board.source.erase(from)
	fresh.erase(from)
	fresh[to] = true
	return true


## Puts a letter placed since the shop opened back on the rack.
func take_back(p: Vector2i) -> bool:
	if not fresh.has(p):
		return false
	if board.source.has(p):
		# A spelled letter: the whole word goes back.
		for l in board.source[p]:
			rack.append(l)
		board.source.erase(p)
	elif rack.size() >= rack_size():
		return false
	else:
		rack.append(board.cells[p])
	board.cells.erase(p)
	fresh.erase(p)
	return true


## Turns a bend one side round: on the rack, or placed since the shop opened.
func turn_bend(p: Vector2i) -> bool:
	if not fresh.has(p) or not Board.is_bend(board.cells[p]):
		return false
	board.cells[p] = Board.turned(board.cells[p])
	return true


func turn_rack(i: int) -> bool:
	if i < 0 or i >= rack.size() or not Board.is_bend(rack[i]):
		return false
	rack[i] = Board.turned(rack[i])
	return true


## Throws a letter away, from the board or the rack. No gold back.
func delete(p: Vector2i) -> void:
	board.cells.erase(p)
	board.source.erase(p)
	fresh.erase(p)


func delete_rack(i: int) -> void:
	if i >= 0 and i < rack.size():
		rack.remove_at(i)


static func grow_price(times: int, off: int) -> int:
	return maxi(0, GROW + GROW_STEP * times - off)


func grow_cost() -> int:
	return grow_price(grown, grow_off)


## Condensed boards don't grow.
func grow() -> bool:
	if condensed:
		return false
	var cost := grow_cost()
	var shift := board.grow_shift()
	if gold < cost or not board.grow():
		return false
	var moved := {}
	for p in fresh:
		moved[p + shift] = true
	fresh = moved
	gold -= cost
	grown += 1
	grow_off = 0
	return true


## No run of two or more letters that isn't a word (either way, on hexes).
static func clean(b: Board) -> bool:
	for line in b.lines():
		var run := ""
		var span: int = line[1].size()
		for i in span + 1:
			if i < span and b.cells.has(line[1][i]):
				run += b.cells[line[1][i]]
				continue
			if run.length() >= 2 and Board._reads(run, true) < 0:
				return false
			run = ""
	return true


func loss_cost() -> int:
	return mini(round_no, MOST_LOST)


func alive_rivals() -> Array[int]:
	var out: Array[int] = []
	for i in rivals.size():
		if rivals[i].alive():
			out.append(i)
	return out


## Starts the rest of the lobby's round, in the background: the other rivals
## fight each other and shop for the next round.
func start_round() -> void:
	if others != null:
		return
	Letters.entries()
	var rest := alive_rivals()
	rest.erase(foe)
	others = Thread.new()
	others.start(_play_others.bind(rest, loss_cost()))


## After your fight: losers lose lives, everyone still in shops for the next
## round.
func result(won: bool) -> void:
	start_round()
	others.wait_to_finish()
	others = null
	fresh.clear()
	unenter()
	var cost := loss_cost()
	var them := rivals[foe]
	them.last_foe = -1
	_settle(them, not won, cost)
	lost = 0 if won else cost
	lives -= lost
	gold += CONDENSED_GOLD if condensed else (WIN_GOLD if won else LOSE_GOLD)
	grow_off += 1
	round_no += 1
	if over():
		return
	if them.alive():
		them.turn()
	restock()
	_next_foe()


func _play_others(rest: Array[int], cost: int) -> void:
	# In pairs, not against who they just fought if it can be helped.
	for attempt in 10:
		for k in range(rest.size() - 1, 0, -1):
			var j := lobby_rng.randi() % (k + 1)
			var t := rest[k]
			rest[k] = rest[j]
			rest[j] = t
		var ok := true
		for k in range(0, rest.size() - 1, 2):
			if rivals[rest[k]].last_foe == rest[k + 1]:
				ok = false
		if ok:
			break
	for k in range(0, rest.size() - 1, 2):
		var a := rivals[rest[k]]
		var b := rivals[rest[k + 1]]
		var a_won := Fight.new(a.board, b.board, lobby_rng.randi() % 100000).play_out() == 0
		a.last_foe = rest[k + 1]
		b.last_foe = rest[k]
		_settle(a, a_won, cost)
		_settle(b, not a_won, cost)
	if rest.size() % 2 == 1:
		var odd := rivals[rest[-1]]
		odd.last_foe = -2
		_settle(odd, ghost == null or Fight.new(odd.board, ghost, lobby_rng.randi() % 100000).play_out() == 0, cost)
	for i in rest:
		if rivals[i].alive():
			rivals[i].turn()


func _settle(r: Rival, won: bool, cost: int) -> void:
	r.result(won)
	if not won:
		r.lives -= cost
		if not r.alive():
			ghost = r.board.copy()


## Next opponent: one you haven't met since you last met them all, and not the
## one you just fought if there's anyone else.
func _next_foe() -> void:
	var alive := alive_rivals()
	var fresh := alive.filter(func(i): return not i in met)
	if fresh.is_empty():
		met.clear()
		fresh = alive.filter(func(i): return i != foe or alive.size() == 1)
	foe = fresh[rng.randi() % fresh.size()]
	met.append(foe)


## Endless: after a win, every rival comes back with full lives and its board,
## and carries on building.
func keep_going() -> void:
	for r in rivals:
		r.lives = LIVES
		r.last_foe = -1
	ghost = null
	met.clear()
	restock()
	_next_foe()


func over() -> bool:
	return lives <= 0 or alive_rivals().is_empty()


## Where you finished: 1 + the rivals still in.
func finish() -> int:
	return 1 + (alive_rivals().size() if lives <= 0 else 0)
