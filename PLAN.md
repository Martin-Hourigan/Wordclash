# WORDCLASH (working title)

Martin, 2026-12-09: "for now with no themeing they are just two scrabble boards doing damage to
each other, each word triggers on its own timer." Built on my assumptions ("just make some
assumptions and make a new project"). Replaces Wordmarch (no marching soldiers).

## Martin's rules
- Two plain grid boards (no Scrabble look, name, board layout or tile values) hit each other.
- Each word strikes on its own timer.
- Letters do a small amount alone; in a word they do proper damage.
- No rearranging once placed ("unless by special circumstances" - none yet). Letters can be deleted.
- Longer words get more, but gently: 2 letters x0.75, 3 x1.0, then +0.2 a letter (6 = x1.6).
- Buying rows/columns makes the board bigger.
- Letter shapes do different things (capitals). Q is its own case.
- Sentences: parked.

## My defaults (all placeholders)
- Shop 6 letters from a weighted bag, reroll 1. Rack 7. Start 10 gold, win +10, lose +8, 3 lives.
- Price = tier: 1 (A E I O U L N R S T), 2 (B C D G H M P), 3 (F K V W Y), 4 (J Q X Z).
- Letter health 8 + 4 per tier. A letter alone hits half its tier.
- Word hit = sum of its letters' tiers x length bonus, every 3 s. A letter only counts for the
  longest word it's in (stops short words riding on long ones).
- Martin: "just have the words deal damage to the opponent ... if there are ones that stun or
  freeze, they do affect the words, but otherwise it's just direct damage." Letters have no health.
- Board health 60. Shapes (my guesses), counted only for letters whose longest word it is:
  - plain A E I O U L N R S T: damage only (common letters; Martin asked why freeze had so many)
  - sharp K M V W X Y Z: hits twice as hard
  - long F H J: freezes a random enemy word 0.75 s per letter (its timer stops)
  - round C G: +2 shield per letter each strike (shield soaks damage first, max 20)
  - loop B D P: heals your board 1.5 per letter each strike
  - Q: its word strikes twice as often
- Letters in no word (alone, or a run that isn't a word): half their tier as plain damage, no shape.
- A new column goes on at the left. Rows add at the
  bottom. First one costs 5, +2 each after.
- Fight ends when a board's health runs out, or after 90 s (more health left wins).
- Enemy (Martin: "simulate them buying letters from a store and attempting to arrange words"):
  a rival with the same gold as you (10 to start, +10 win / +8 loss), its own shop of 6 and a rack
  of 7, starting from an empty 5x5 board. Each round it shops twice (vowels first when short,
  then cheaper letters), places up to 4 words a time, the best-hitting word it can make, across
  from its front column or crossing its own letters (it may borrow one board letter). It buys a
  column or row once its board is half full. It keeps its board between fights.
- Word list: ENABLE (public domain), 2-9 letters.

## Open
- Odd short words (MI, AAS) are allowed; Martin is fine with it since short words are weak.
- Deleting gives no gold back. Should it?
- Which letter shapes do what, and whether round/loop/long/sharp are the right groups.
- Special circumstances that allow rearranging.

## 0.3: screens and colours
- Asked for: portrait mode, auto-rotate by default; a main menu with options; the fight on its own screen; rounded tiles sitting in the squares; letters in no word a dull colour, words coloured from a theme you pick (rainbow or another swatch); don't show what the enemy will bring.
- My defaults: themes RAINBOW, SUNSET, OCEAN, FOREST, CANDY, EARTH; each word takes the next colour of the theme in reading order, a shared letter takes its longest word's colour; shop and rack letters are light grey; ROTATION option AUTO / PORTRAIT / LANDSCAPE; the phone's back button goes to the menu.
- Open: tiles no longer show their shape group by colour, so nothing on screen says which letters are sharp, long, round, loop or Q.

## The lobby (after 0.3)
- Asked for: the neck connector between letters of a word; 7 other simulated players, rotating opponents like the Battlegrounds-style autobattlers; losses cost more lives in later rounds; rivals named with a random adjective + noun.
- My defaults: 15 lives; a loss costs the round number, up to 5; you meet every rival still in before a repeat, never the same one twice running; the rest fight each other in the background; an odd one out fights the last board knocked out; last one standing wins, you're told your place; NEXT name + PLAYERS list (in landscape the list is always shown); you still never see a board before the fight; the adjective and noun lists (30 each).

## Moving letters, words inside runs (after 0.4)
- Asked for: letters placed since entering the shop can be moved and taken back to the rack before the fight; a letter put in front of a word (Y + GO) is just a loose letter, the word still counts.
- My defaults: tap a letter placed this shop, then an empty square to move it, or the rack (outlined) to take it back; a run that isn't a word counts the words inside it, covering as many letters as it can with as few words as it can.

## Drag and drop (after 0.5)
- Asked for: drag and drop as well as tap-tap, for buying from the shop and moving tiles, only when tiles can move; a held tile looks lifted and wobbles.
- My defaults: drag from the shop to the rack (buy) or straight onto an empty square (buy and place, even with a full rack); from the rack onto a square; a tile placed this shop to another square or back to the rack. The held tile sits a little above the finger, 15% bigger, with a shadow and a small rocking wobble; the square or rack under it lights up.

## Hex mode (after 0.6)
- Asked for: a hexagon mode, words in any direction, a palindrome only counted once; maybe arrows showing which way a word reads; same inset tiles and neck joins, hexes with slightly rounded corners. Bend tiles (as in Hexabble) wanted, not yet designed.
- My defaults: PLAY SQUARES / PLAY HEXES on the menu, each starts its own run; hex rows offset half a hex (rows and columns still bought the same way); three lines (across, down-right, down-left), each read either way; a stretch of a line counts as one word however it reads (so NO/ON, not just palindromes, count once), forwards if it's a word that way; arrows on the necks only on hexes; rivals place words forwards along the three lines.
- Bend tiles: a tile of its own (asked for), sharp or wide corners, turned round by tapping it again (rack, or placed this shop). My defaults: hexes only; price 2; each shop slot is a bend one time in ten, half sharp, half wide; a bend has no letter and doesn't hit; round a sharp bend the letters either side touch, so they also make their own straight word (it only counts if it's the longest for its letters).

## Hexagon arena, turning, word list (after 0.7)
- Asked for: keep bends but switch them off; 2 less gold a round; the hex arena starts as a hexagon; turn the arena (letters go round with it); a list of your words, pull-out, showing what each does, tap one to light it up; a setting that turns the board when you make a word or pick one in the list so it reads left to right.
- My defaults: wins pay 8, losses 6 (rivals too); the hexagon is 19 hexes (two rings round the middle), +SIDE adds the next side of the next ring (6 sides a ring, up to 4 rings); TURN turns a sixth at a time, letters stay upright, it animates; the turn is only how you see it (words read the same); the WORDS list slides up over the shop in portrait, in from the right in landscape, longest-hitting first, showing damage per strike, how often, freeze/shield/heal; the setting is on by default; on squares there's no turning.

## v0.10: clockwise growth, cheaper each round, endless
- Martin: growth goes clockwise. Hexes keep the hexagon shape, no hex with only 2 neighbours: a ring goes 2 first, then 3s all the way round (the last piece is the 1 closing corner). Squares clockwise too, one +SIDE button.
- Martin: the upgrade gets 1 cheaper each round (defaults agreed: down to 0; after buying, the next starts at 5 + 2 per +SIDE bought; rivals the same).
- Martin: endless after you win, as an option; rivals are kept and keep building.
- My defaults: growth starts at the top (hex top edge, squares top row); ENDLESS AFTER A WIN is on by default; on KEEP GOING every rival comes back with full lives and its board, and again each time you knock them all out.

## Spin by drag, fight with nothing
- Martin: rotating is a drag, then it snap-spins to the closest orientation with some wobble.
- Martin: you can save your money, so a round can start with nothing bought or placed (FIGHT always on).
- My defaults: hexes only (squares don't turn); the drag starts anywhere on the board that isn't a tile you can pick up; TURN stays; the spring (TURN_PULL 160, TURN_DAMP 10) also drives TURN and the auto-turn, so they wobble too.
- Martin: hex growth adds two edges at a time, first is 5 (then 6, then 7 closing the ring; next ring 7, 8, 9).

## Crossing words count; hexes lean while spinning
- Martin: words that cross (HI across HER and LIEF) count as words too; the old rule was only meant to stop HI + HIS in one line, and a line is already read as one stretch, so it stays HIS. A letter now counts for every word it's in. (Side effect, bends are off anyway: round a sharp bend the touching letters make their own word, and that now counts too.)
- Martin: mid-spin the hexes must turn with the board, letters upright, so the connectors meet the edges cleanly.
- Fixed: rivals shuffled with the global random generator, so a seed didn't always play the same (a test failed now and then).

## CONDENSED mode
- Martin: a mode where you form a word and only its first letter goes on the board; you can make other words with those; each letter does something; condenses the game; start with a smaller field, 3x3, squares. Menu branches: mode, then shape.
- Martin: you get a full row of letters like a word-tile game, free; one free reroll per turn, each other costs; a reroll only rerolls the letters you haven't taken; spell as many words as the letters allow.
- My defaults: modes named CLASSIC and CONDENSED (placeholders); HEXES greyed under CONDENSED; the rack tops back up to 7 each round (unused letters stay); a placed letter strikes as the whole word it was spelled from (its hits x length bonus, its letters' freeze/shield/heal) and the letters on the board also make words with each other that strike as normal; tap rack letters to spell (in order, tap again to take one out), the row lights when it's a word, then tap an empty square; extra rerolls cost 1 (REROLL); taking a placed letter back returns its whole word; rivals spell their best word and put its letter where their board hits hardest (one free reroll if they can't spell); the 3x3 board draws bigger (up to 64/72 px a square); +SIDE grows it clockwise up to 9x9.

## Any direction, squares turn, ENTER, drag in CONDENSED
- Martin: words can go in any direction; on squares too ("facing up or what have you"). Done as: rows and columns read either way (like hex lines), arrows on the necks on squares too. Not diagonals (ask).
- Martin: squares can rotate, in all modes: drag spin + TURN, a quarter at a time, words auto-turn to read across.
- Martin: CONDENSED keeps drag and drop; a confirm to enter the word so it becomes the word, then place it. Done as: ENTER next to the spelling row; the entered word is one tile (its first letter, the word beside it) to drag or tap onto the board, or drag back to the rack to undo; one entered word at a time; REROLL moved next to +SIDE; rack letters drag into the spelling row and back out.

## CONDENSED: hexes, slow gold, bigger fixed board
- Martin: CONDENSED on hexes too.
- Martin: gold has to be way less (could reroll ~10 times); maybe 1 or 2 a round. Done as: start 0, +1 a round win or lose (CONDENSED_GOLD), gold only buys rerolls (1 each after the free one).
- Martin: remove the area limit, just a bigger square: 5x5, and the equivalent hexagon. Done as: squares 5x5, hexes the 19-hex hexagon, and no +SIDE in CONDENSED (REROLL takes its place). Rivals don't grow either.
- Martin: make the arenas bigger, 7x7, and the same ratio for the hexagon. Done as: 7x7 squares, the 37-hex hexagon (7 across the middle), CONDENSED_SIZE / CONDENSED_RING.

## Rivals spell common words; steeper length bonus; orbiting fight screen
- Martin: CONDENSED rivals were almost impossible to beat; check their buying and attack maths. Both were right: they found the best word in the whole 105k list every round (HUNKER, FUGIO...). Martin picked: rivals spell only common words. Done as: data/common.txt, the top 5,000 headwords of the 12dicts 2+2+3 frequency list (public domain) with their forms, ~12,800 words that are also in ENABLE. Rivals use it in both modes; boards still read every ENABLE word.
- Martin: longer words get more of a bonus the longer they are; keep the old start, 5 = x1.5, 6 = x1.9, 7 = x2.4, following that pattern (each step +0.1 more): 8 = x3.0, 9 = x3.7. 2 letters stay x0.75, 3 x1, 4 x1.2. No extra bonus for big letters (not asked yet).
- Martin: see the enemy's words. Fight layout: the biggest connected clump of letters rotates slowly like a spaceship, smaller ones orbit, two similar-sized ones circle each other (fake gravity), drawn smaller, a line between the sides like FTL, and a full word list on the left, biggest to smallest, that you can swipe away; when it's out the sides move right / zoom out.
- My defaults: "similar size" = within one letter (they pair up and circle their shared middle, weighted by size, PAIR_TURN 8 s); the ship turns once in 40 s (SHIP_TURN), other clumps spin 20 s (SPIN), alternating ways; orbiting clumps share an orbit, evenly spaced, as many as fit, smaller ones further out, nearest orbit 15 s round to furthest 6 s (ORBIT_SLOW/FAST); tiles at most 22 px (ORBIT_TILE), and each side sized to fill its own half (so the two sides can be drawn at different sizes); the list shows both sides (yours in cream, theirs in red), words longest first then by damage, loose letters dimmer at the bottom, the damage of one strike, and a row lights up as it strikes; it starts open each fight, swipe left to hide it, a tab at the left edge (tap or swipe right) brings it back, drag up/down to scroll. The fight banner now says +1 GOLD in CONDENSED (it said the classic amounts).
- Martin: combat zoomed in more; the list split by the same line as the fight; the totals (attack, defence etc.) at the top; each word's number in a column to the left of the words, the total at the top. Done as: fight tiles 15-34 px (ORBIT_MIN/ORBIT_TILE), when they don't fit the orbits close in and outer clumps can pass over each other (Martin: keep the bigger tiles); list = two columns (yours, theirs) in landscape, theirs over yours in portrait with the fight's line running across; each part: ATTACK (one strike of every word added up), DEFENCE (shield), HEAL, FREEZE, then the words; each part scrolls on its own. DEFENCE is Martin's word; the game still says SHIELD elsewhere (ask).

## Newest update, no numbers on letters, 10 letters
- Martin: updating must get the newest version, not step 17 -> 18 (he had to download one by one). It already asked GitHub for the latest release, but only when the game opened, and the APK link / downloaded file from then was used on the tap. Now a tap on UPDATE / INSTALL looks up the newest release again first (and only re-downloads if it's a newer one than the file it has), and coming back to the game re-checks too.
- Martin: take the numbers off the letters. Done everywhere except the CLASSIC shop, where the corner number is the price (my default; ask).
- Martin: at least 10 letters a turn. Done as: the CONDENSED rack tops up to 10 (CONDENSED_RACK), rivals too. CLASSIC unchanged (rack holds 7, shop 6) (ask).
- Martin (later, not built): base things on word length and which letters; letters will get their own things soon.
- Martin: keep it called SHIELD. The fight list says SHIELD (was DEFENCE).
- Martin: separate the words that make a tile from the words made from tiles. Done as: each side's list in three groups split by thin lines: words spelled into tiles, then words the tiles make on the board, then letters in no word (my default: no headings).
- Martin: FIGHT near the top, he hits it by accident at the bottom. Done as: portrait, next to PLAYERS under MENU (the rack etc. move down into the freed space); landscape, left of MENU.
- Martin: give the bots 1 less letter, they're too good at spelling. Done as: CONDENSED rivals' rack tops up to 9 (RIVAL_RACK), yours 10.

## Letters retooled: effects by colour, defence, poison
- Martin: look at all the letters again; add poison / damage over time and other damage types; defence much higher, since late fights end in one volley; shield stays separate and blocks damage, defence reduces it, based on the total number of letters in all your words. Letters need a symbol or a colour saying what they are. The first letter of a word gets a boost for the word's length; letters of the same kind in a word (TH, two freezes) boost each other.
- Agreed table (Letters.KIND): plain AEIOU; poison SJ; pierce MNVW; double damage KXYZ; freeze FHLT; shield CDG; heal BPR; quick Q. Rarer letters do more (x tier).
- Agreed: damage through defence = 10 / (10 + letters), so 10 = 1/2, 20 = 1/3, 40 = 1/5. Counts spelled words and board words. Pierce skips defence (shield still blocks it); poison skips shield (defence still cuts it), over 6 s, doses stack. Shield's limit 20 -> 60.
- My defaults: same kind anywhere in the word, +25% each extra letter, on all of them (SAME); the first letter's boost is the word's length bonus on its effect (damage letters already get it through the word's damage, so nothing extra; never less than x1); pierce only covers its own letter's damage; amounts per tier: poison 2, freeze 0.25 s, shield 0.75, heal 0.5 (shield 1 / heal 0.75 made some late fights stall to the 90 s limit).
- My defaults: the whole tile is coloured by what its letter does, everywhere; darker if it's in no word; joins take the colour of the word's main effect (Martin; Letters.main_kind: tiers added up by kind, first letter x length bonus, vowels ignored). The WORDS panel and the fight list name the effects in the same colours. Poison still to come shows green at the end of the health bar. Martin: the WORD COLOURS setting is gone; the menu title uses the letter colours.
- Martin: poison skips defence as well as shield, and does less: 1 per tier (was 2, cut by defence).
- Open: rivals still pick words by damage only.

## The spelled word on its tile
- Martin: a word tile also shows its base word, much smaller. Done as: along the bottom of the tile (board, fight, and while held), as big as fits across; the letter moves up a little and is slightly smaller.
