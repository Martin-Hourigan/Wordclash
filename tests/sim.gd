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
	# A letter counts only for its longest word.
	b = _board("CATS./A..../T....")
	var ws := b.words()
	var best := Board.longest(ws)
	check(ws[best[Vector2i(0, 0)]]["text"] == "CATS", "the shared C counts for CATS, not CAT")
	check(Letters.length_bonus(2) < Letters.length_bonus(3) and Letters.length_bonus(6) < 2.0, "longer words hit harder, but not by length times")
	# Growing: a column goes on at the back, letters move with it.
	check(b.grow(true) and b.cols == 6 and b.cells.get(Vector2i(1, 0)) == "C", "a new column at the back")
	# Shop and rack.
	var run := Run.new(1)
	var g := run.gold
	var l := run.shop[0]
	check(run.buy(0) and run.rack == [l] and run.gold == g - Letters.price(l), "buying a letter", str(run.rack))
	check(run.place(0, Vector2i(2, 2)) and run.board.cells[Vector2i(2, 2)] == l and run.rack.is_empty(), "placing it")
	run.rack.append("A")
	check(not run.place(0, Vector2i(2, 2)), "no placing on a letter")
	run.delete(Vector2i(2, 2))
	check(run.board.cells.is_empty(), "deleting it")
	run.gold = 100
	check(run.grow(false) and run.board.rows == 6 and run.grow_cost() > Run.GROW, "buying a row costs more each time")
	# The enemy is made of real words.
	for i in 6:
		var e := Run.new(i).wave(1 + i)
		var in_words := {}
		for w in e.words():
			for p in w["cells"]:
				in_words[p] = true
		check(not e.cells.is_empty() and in_words.size() == e.cells.size(), "enemy board %d is all words" % i, str(e.cells))
	# Fights end, both ways.
	var big := Fight.new(_board("SWORD/O..../WAKE./....."), _board("AT"), 3)
	check(big.play_out() == 0, "a full board beats AT", str(big.winner))
	var small := Fight.new(_board("AT"), _board("SWORD/O..../WAKE./....."), 3)
	check(small.play_out() == 1, "AT loses to a full board", str(small.winner))
	for i in 5:
		var r := Run.new(i)
		var f := Fight.new(r.wave(4), r.wave(4), i)
		check(f.play_out() >= 0 and f.t <= Fight.LIMIT + 0.1, "stage-4 boards finish in time", str(f.t))
	for i in Run.LIVES:
		run.result(false)
	check(run.over(), "three losses end the run")
	print("DONE fails=%d" % fails)
	quit()
