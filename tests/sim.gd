extends SceneTree
## Headless checks: the board, the shop, and fights that end.
## Run: godot --headless --path . --script res://tests/sim.gd

var fails := 0


func check(ok: bool, what: String, got := "") -> void:
	if not ok:
		fails += 1
		print("FAIL: ", what, ("  (got %s)" % got) if got != "" else "")


func _board(rows: String, c := 5, r := 5) -> Board:
	var b := Board.new(c, r)
	var lines := rows.split("/")
	for y in lines.size():
		for x in lines[y].length():
			if lines[y][x] != ".":
				b.place(Vector2i(x, y), lines[y][x])
	return b


func _texts(b: Board) -> Array:
	var out := []
	for w in b.words():
		out.append(w["text"])
	out.sort()
	return out


func _initialize() -> void:
	check(Letters.is_word("CAT") and Letters.is_word("QUARTZ") and not Letters.is_word("XQZT"), "the word list")
	# Words read across and down; runs that aren't words don't count.
	var b := _board("CAT../A..../T.XQ")
	check(_texts(b) == ["CAT", "CAT"], "CAT across and down, XQ not a word", str(_texts(b)))
	check(_texts(_board("YGO")) == ["GO"], "YGO: a loose Y, then GO", str(_texts(_board("YGO"))))
	check(_texts(_board("CATS")) == ["CATS"], "a whole word stays whole", str(_texts(_board("CATS"))))
	check(_texts(_board("TAC")) == ["CAT"], "squares read either way: TAC is CAT", str(_texts(_board("TAC"))))
	# A shared letter counts for both words it's in.
	b = _board("CATS./A..../T....")
	var hits := {}
	for k in Fight.list(b):
		hits[k["text"]] = k["dmg"]
	check(hits.size() == 2 and is_equal_approx(hits["CAT"], 4.0 * Letters.length_bonus(3)), "the shared C counts for CATS and CAT", str(hits))
	var bonus := []
	for n in range(2, 10):
		bonus.append(snappedf(Letters.length_bonus(n), 0.01))
	check(str(bonus) == "[0.75, 1.0, 1.2, 1.5, 1.9, 2.4, 3.0, 3.7]", "the length bonus grows faster the longer the word", str(bonus))
	check(Letters.entries().size() > 10000 and not Letters.entries().any(func(e): return e[0] == "FUGIO"), "rivals spell from common words", str(Letters.entries().size()))
	var groups := _board("CAT../...../..I../..S..").clumps()
	check(groups.size() == 2 and groups[0].size() == 3 and groups[1].size() == 2, "letters that touch are one clump", str(groups))
	# Hexes: three lines, read either way; a palindrome is one word.
	var hx := Board.new(5, 5, true)
	var at := Vector2i(1, 0)
	for l in "TAC":
		hx.place(at, l)
		at = hx.step(at, Board.HEX_AXES[2])
	check(_texts(hx) == ["CAT"], "TAC down-left on hexes reads CAT backwards", str(_texts(hx)))
	check(hx.words()[0]["cells"][0] == hx.step(Vector2i(1, 0), Board.HEX_AXES[2], 2), "its cells in reading order")
	var pal := Board.new(5, 5, true)
	for i in 4:
		pal.place(Vector2i(i - 2, 0), "NOON"[i])
	check(_texts(pal) == ["NOON"], "a palindrome counts once", str(_texts(pal)))
	# Bends: CA across into a wide bend, then T down-right: CAT. A sharp
	# bend the wrong way round stops it.
	var bd := Board.new(5, 5, true)
	bd.place(Vector2i(-2, 0), "C")
	bd.place(Vector2i(-1, 0), "A")
	bd.place(Vector2i(0, 0), "W1")
	bd.place(bd.step(Vector2i(0, 0), Board.HEX_DIRS[1]), "T")
	check(_texts(bd) == ["CAT"], "a word round a wide bend", str(_texts(bd)))
	check(bd.words()[0]["path"].size() == 4, "its path goes through the bend")
	bd.cells[Vector2i(0, 0)] = "S1"
	check(_texts(bd).is_empty(), "a bend that doesn't face the word stops it", str(_texts(bd)))
	# Round a sharp bend, the letters either side touch: AT, as well as CAT.
	bd.cells.erase(bd.step(Vector2i(0, 0), Board.HEX_DIRS[1]))
	bd.cells[Vector2i(0, 0)] = "S2"
	bd.place(bd.step(Vector2i(0, 0), Board.HEX_DIRS[2]), "T")
	check(_texts(bd) == ["AT", "CAT"], "a word round a sharp bend", str(_texts(bd)))
	check(Board.turned("S5") == "S0", "turning a bend goes round")
	# Round a sharp bend the letters either side touch: CAT, and AT straight across.
	check(Fight.list(bd).size() == 2, "a bend doesn't strike on its own", str(Fight.list(bd).size()))
	var hg := Board.new(5, 5, true)
	check(hg.capacity() == 19, "a hex board starts as a hexagon of 19", str(hg.capacity()))
	var pieces := []
	for i in 3:
		var before := hg.capacity()
		hg.grow()
		pieces.append(hg.capacity() - before)
		for p in hg.spaces:
			var near := 0
			for d in Board.HEX_DIRS:
				if hg.spaces.has(p + d):
					near += 1
			if near < 3:
				check(false, "no hex with only two neighbours", "%s after piece %d" % [p, i])
	check(pieces == [5, 6, 7], "the next ring goes two edges at a time: 5, 6, 7", str(pieces))
	check(hg.capacity() == 37 and hg.ring == 3, "three pieces make the next ring", str(hg.capacity()))
	var hr := Rival.new(4, true)
	for k in 4:
		hr.turn()
		hr.result(true)
	var hin := {}
	for w in hr.board.words():
		for q in w["cells"]:
			hin[q] = true
	check(hr.board.cells.size() > 4 and hin.size() == hr.board.cells.size(), "a hex rival spells real words", str(hr.board.cells))
	# Growing clockwise: a row on top (letters move down), then a column at the right.
	check(b.grow() and b.rows == 6 and b.cells.get(Vector2i(0, 1)) == "C", "a new row on top")
	check(b.grow() and b.cols == 6 and b.cells.get(Vector2i(0, 1)) == "C", "then a column at the right")
	# Shop and rack.
	var run := Run.new(1)
	var g := run.gold
	var l := run.shop[0]
	check(run.buy(0) and run.rack == [l] and run.gold == g - Letters.price(l), "buying a letter", str(run.rack))
	check(run.place(0, Vector2i(2, 2)) and run.board.cells[Vector2i(2, 2)] == l and run.rack.is_empty(), "placing it")
	run.rack.append("A")
	check(not run.place(0, Vector2i(2, 2)), "no placing on a letter")
	check(run.move(Vector2i(2, 2), Vector2i(0, 0)) and run.board.cells.has(Vector2i(0, 0)), "moving it this shop")
	check(run.take_back(Vector2i(0, 0)) and run.rack.size() == 2 and run.board.cells.is_empty(), "taking it back to the rack")
	run.rack.remove_at(1)
	check(run.place(0, Vector2i(2, 2)), "placing it again")
	run.delete(Vector2i(2, 2))
	check(run.board.cells.is_empty(), "deleting it")
	run.gold = 100
	check(run.grow() and run.board.rows == 6 and run.grow_cost() > Run.GROW, "growing costs more each time")
	var price := run.grow_cost()
	run.result(true)
	check(run.grow_cost() == price - 1, "and 1 less each round", str(run.grow_cost()))
	# The rival buys letters and spells real words, more of them as it goes.
	for i in 4:
		var rv := Rival.new(i)
		var sizes := []
		for round_no in 5:
			rv.turn()
			rv.result(round_no % 2 == 0)
			sizes.append(rv.board.cells.size())
		var in_words := {}
		for w in rv.board.words():
			for p in w["cells"]:
				in_words[p] = true
		check(sizes[0] > 0 and sizes[4] > sizes[0], "rival %d builds up" % i, str(sizes))
		check(in_words.size() == rv.board.cells.size(), "rival %d's letters are all in words" % i, str(rv.board.cells))
		check(rv.rack.size() <= Run.RACK and rv.gold >= 0, "rival %d plays by the shop's rules" % i)
	var t0 := Time.get_ticks_msec()
	Rival.new(9).turn()
	print("a rival turn: %d ms" % (Time.get_ticks_msec() - t0))
	# Fights end, both ways.
	# What letters do, one kind at a time.
	var ks := Fight.list(_board("WAX/CUB/FIT/Q.."))
	var by := {}
	for k in ks:
		by[k["key"].substr(0, 3)] = k
	check(by["WAX"]["dmg"] > by["FIT"]["dmg"], "X hits twice as hard", str(ks))
	check(by["CUB"]["shield"] > 0.0 and by["CUB"]["heal"] > 0.0, "C shields, B heals")
	check(by["FIT"]["freeze"] > 0.0 and by["WAX"]["freeze"] == 0.0, "F freezes, A and X don't")
	check(Letters.main_kind("THE") == "freeze" and Letters.main_kind("AYE") == "double" and Letters.main_kind("AIE") == "plain", "a word's main effect")
	check(Letters.KIND.size() == 26, "every letter does something")
	var one := Fight._striker("", "HOE", [])  # tier 2 freeze, first, length x1
	check(is_equal_approx(one["freeze"], 0.5), "H freezes for half a second", str(one))
	check(is_equal_approx(Fight._striker("", "THE", [])["freeze"], 0.75 * 1.25), "T and H boost each other")
	check(is_equal_approx(Fight._striker("", "HOUSE", [])["freeze"], 0.5 * 1.5), "the first letter's effect gets the length bonus")
	check(is_equal_approx(Fight._striker("", "HOUSE", [])["poison"], 1.0), "a later letter's doesn't")
	# WAX: W pierces, the rest is cut by defence. One strike, by hand.
	var pf := Fight.new(_board("WAX"), _board("AT"), 1)
	check(pf.defence == [3, 2], "defence is the letters in words", str(pf.defence))
	var wax: Dictionary = pf.strikers[0][0]
	pf._strike(0, wax)
	var wants: float = 60.0 - wax["pierce"] - (wax["dmg"] - wax["pierce"]) * 10.0 / 12.0
	check(wax["pierce"] > 0.0 and is_equal_approx(pf.core[1], wants), "pierce skips defence", str(pf.core[1]))
	# Poison goes under a shield, and does all its damage in six seconds.
	var po := Fight.new(_board("IS"), _board("AT"), 1)
	po.shield[1] = 60.0
	po._strike(0, po.strikers[0][0])
	po.strikers = [[], []]
	var dose := po.poison_left(1)
	for i in 200:
		po.step(1.0 / 30.0)
	check(is_equal_approx(dose, 1.0) and absf(60.0 - po.core[1] - dose) < 0.01 and po.poison[1].is_empty(), "poison skips defence and shield", str(po.core[1]))
	var lone := Fight.list(_board("Q"))
	check(lone.size() == 1 and lone[0]["every"] == Fight.EVERY and lone[0]["dmg"] == Letters.TIER["Q"] * Letters.LOOSE, "a lone letter: plain damage")
	var fz := Fight.new(_board("FIT"), _board("AT"), 1)
	for i in 400:
		fz.step(1.0 / 30.0)
	check(not fz.frozen[1].is_empty(), "FIT froze AT")
	var big := Fight.new(_board("SWORD/O..../WAKE./....."), _board("AT"), 3)
	check(big.play_out() == 0, "a full board beats AT", str(big.winner))
	var small := Fight.new(_board("AT"), _board("SWORD/O..../WAKE./....."), 3)
	check(small.play_out() == 1, "AT loses to a full board", str(small.winner))
	for i in 3:
		var r := Run.new(i)
		for k in 4:
			r.result(true)
		var f := Fight.new(r.enemy, r.enemy, i)
		check(f.play_out() >= 0 and f.t <= Fight.LIMIT + 0.1, "stage-5 boards finish in time", str(f.t))
	# The lobby: you meet all seven before a repeat, never the same one twice running.
	var lob := Run.new(5)
	var seen := []
	var last := -1
	var rounds := 0
	while not lob.over() and rounds < 40:
		check(lob.foe != last, "not the same rival twice running")
		last = lob.foe
		if rounds < Run.RIVALS and lob.alive_rivals().size() == Run.RIVALS:
			check(not lob.foe in seen, "a new rival each round until all are met", str(seen))
		seen.append(lob.foe)
		lob.result(rounds % 2 == 0)
		rounds += 1
	check(lob.over(), "the lobby ends", str(rounds))
	if lob.lives > 0:
		lob.keep_going()
		check(not lob.over() and lob.alive_rivals().size() == Run.RIVALS, "endless: everyone comes back")
	print("lobby: %d rounds, place %d" % [rounds, lob.finish()])
	check(Run.new(1).loss_cost() == 1, "a first-round loss costs one life")
	# Condensed: a free rack of ten, a word puts its first letter down and
	# strikes as the whole word; one free reroll a round.
	var cd := Run.new(3, false, true)
	check(cd.rack.size() == 10 and cd.board.cols == 7 and cd.shop.is_empty() and cd.gold == 0, "condensed: ten free letters, a 7x7 board, no gold", str(cd.rack))
	check(not cd.grow(), "condensed: the board doesn't grow")
	cd.rack.assign(["C", "A", "T", "S", "E", "E", "E"])
	check(not cd.spell([2, 0, 1], Vector2i(1, 1)) and cd.board.cells.is_empty(), "condensed: TCA isn't a word, nothing goes down")
	check(cd.enter([0, 1, 2, 3]) and cd.entered == "CATS" and cd.rack.size() == 3, "condensed: entering CATS", str(cd.rack))
	check(not cd.enter([0, 1]), "condensed: one entered word at a time")
	check(cd.place_entered(Vector2i(0, 0)) and cd.board.cells[Vector2i(0, 0)] == "C" and cd.entered == "", "condensed: CATS puts down its C", str(cd.rack))
	var tile_hit := 0.0
	for k in Fight.list(cd.board):
		tile_hit = k["dmg"]
	check(is_equal_approx(tile_hit, Fight._striker("", "CATS", [])["dmg"]), "condensed: the C strikes as CATS", str(tile_hit))
	check(cd.take_back(Vector2i(0, 0)) and cd.rack.size() == 7 and cd.board.cells.is_empty(), "condensed: taking it back returns the whole word")
	var g0 := cd.gold
	check(cd.reroll([0]) and cd.gold == g0 and cd.rack[0] == "E", "condensed: the first reroll is free and keeps picked letters")
	check(cd.reroll_cost() == Run.REROLL, "condensed: the next reroll costs")
	var crv := Rival.new(9, false, true)
	for k in 3:
		crv.turn()
		crv.result(true)
	check(crv.board.cells.size() > 0 and crv.board.source.size() == crv.board.cells.size(), "condensed: a rival spells and places first letters", str(crv.board.source))
	var hcd := Run.new(5, true, true)
	hcd.rack.assign(["C", "A", "T", "E", "E", "E", "E"])
	check(hcd.board.capacity() == 37 and hcd.spell([0, 1, 2], Vector2i(-1, 0)) and hcd.board.cells[Vector2i(-1, 0)] == "C", "condensed hexes: 37 hexes, CAT puts down its C")
	var hrv := Rival.new(6, true, true)
	hrv.turn()
	check(hrv.board.source.size() > 0, "condensed hexes: a rival places letters", str(hrv.board.source))
	var g1 := hcd.gold
	hcd.result(true)
	check(hcd.gold == g1 + Run.CONDENSED_GOLD, "condensed: a round pays 1 gold", str(hcd.gold))
	var saver := Run.new(2)
	check(Fight.new(saver.board, saver.enemy, 1).play_out() == 1, "an empty board can fight (and loses)")
	var losses := 0
	while not run.over():
		run.result(false)
		losses += 1
	check(losses == 5, "losing every fight: out in round 5", str(losses))
	print("DONE fails=%d" % fails)
	quit()
