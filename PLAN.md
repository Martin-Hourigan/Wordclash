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
- Shapes:
  - sharp A K M N V W X Y Z: hits twice as hard
  - long E F H I J L T: the word's hit goes through to the letter behind (half damage)
  - round C G O S U: each one takes 2 off every hit on its word's letters
  - loop B D P R: twice the health
  - Q: its word strikes twice as often
- Targeting: a word hits the enemy's front letter in its row (a down word picks one of its rows).
  An empty row lets the hit through to the board's own health (40). Dead letters break words.
- Your front is your right-hand column; a new column goes on at the back (left). Rows add at the
  bottom. First one costs 5, +2 each after.
- Fight ends when a board's health or letters run out, or after 90 s (more health left wins).
- Enemy: real words crossing on a board that grows a size every 3 stages.
- Word list: ENABLE (public domain), 2-9 letters.

## Open
- Deleting gives no gold back. Should it?
- Which letter shapes do what, and whether round/loop/long/sharp are the right groups.
- Special circumstances that allow rearranging.
