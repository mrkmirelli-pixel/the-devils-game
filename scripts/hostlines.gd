extends RefCounted
## Host-spoken rules. The engines' RULES arrays double as the rulebook text and carry designer notes
## ("stand-in", "not aired", ...). The host reads them through clean(): each sentence that holds a note is
## replaced by a plain player rule from FIX (or dropped when the note is all there is).
const FIX := {
	"The officer and the researchers are shown the reporter's findings": "The officer and the researchers are shown the reporter's findings.",
	"Rank is by the Pieces the show would have paid": "Rank is by the Pieces each role earns.",
	"Each player starts with 20 auction chips": "Each player starts with 20 auction chips (kept in the booth, not transferable), one corner arrow, and 3 Pieces.",
	"Each player starts with a 1-by-1 base": "Each player starts with a 1-by-1 base, one tile-swap coupon, and 3 Pieces.",
	"Coloured cells (red, blue, purple, yellow, green)": "Coloured cells (red, blue, purple, yellow, green) are marked around the circuit, three of each colour.",
	"Play order is red, yellow, green, blue": "Play order is red, yellow, green, blue, shifting one seat later each round.",
	"A round with no line after 120 actions": "A round with no line after 120 actions, including passes, is a draw.",
	"Extra rounds, if needed": "If more rounds are needed, new boards of 1 to 9 are used, with a target that 2 to 5 lines reach.",
	"A cap of ten extra rounds": "At most ten extra rounds are played.",
	"The player with more Pieces chooses who duels in round 1": "The player with more Pieces chooses who duels in round 1; on a tie, the seat order decides.",
	"Players start with 3 Pieces": "Players start with 3 Pieces.",
	"How roles change was not printed": "Roles alternate every round.",
	"The Piece benefit was not aired": "",
	"After eight consecutive ties": "After eight consecutive ties one player is given the action, and a table with no winner after 36 resolved bids is a draw.",
	"Both are stand-ins": "",
	"After four tied auctions": "After four tied auctions, one of the tied seats is drawn to take first place.",
	"Official lockouts are real time": "Answers are ordered by solve time.",
	"A cap of 20 problems": "At most 20 problems are played.",
	"Official boards were printed only as pictures": "Each match uses fresh boards with a computed count.",
	"A disagreement on the split": "A disagreement on the split is divided evenly, with any remainder to the higher priority.",
	"Lay the Grass uses a 114-cell park": "Lay the Grass uses a 114-cell park at 16 players, and a smaller park at a smaller table.",
	"Genius bots remember": "",
	"A tied poker hand is a loss": "A tied poker hand is a loss for the candidate.",
	"Namu's": "",
	"Official terminals trade": "Orders at a terminal trade at the same frozen price, taken one seat at a time.",
	"The official logo path is": "The logo price after round 24 is 2000.",
	"Revealing your best clue early": "Revealing your best clue early is also allowed.",
	"Stand-in: the show's machine": "",
	"Stand-ins: a Piece buys one chip": "A Piece buys one chip, used only when you cannot cover the ante.",
	"Stand-ins: the first marker": "The first marker is set for the match. If several players submit a rainbow chip, the highest card among them places first. A player may only pass while someone else still has to place. The penalty counts every rock on the stand including the tipping one, which then remains as the base.",
	"Stand-ins: the aired rules": "The bullet count and the credit trigger scale with the number of players at the table.",
	"If a player starts a tamper and cannot pay all 6": "If a player starts a tamper and cannot pay all 6 before the trigger, the credits already paid are lost and the swap never happens.",
	"Stand-in: the alternation": "The alternation runs through the whole match.",
	"Stand-in: players are asked one by one in a seeded order": "Players are asked one by one in a rotating order, and the first to doubt wins the buzz.",
	"Stand-in: after a failed doubt": "After a failed doubt the new bank goes to the receiver, who continues the turn.",
	"Stand-in: requests are made": "Requests are made while the doubt round is open and last until the next bank is opened.",
	"Stand-ins: tables of four": "Tables are four players, and any leftover players sit out and rank below the tables. A bank with 5 coins can only be passed with +0 added. Counts are 0 to 5. The match ends after 60 statements at a table and is ranked on the points then.",
	"The aired game ended early": "",
	"Tables of three share a 7 by 7 board": "Tables of three share a 7 by 7 board.",
	"Stand-in: a counter must leave": "A counter must leave its square, never returns through it, and cannot pass through or end on another counter.",
	"Stand-in: the outer edge": "The outer edge of the board takes no walls.",
	"The other two play a rematch on a fresh board": "The other two play a rematch on a fresh board: each has two square and two round counters, placed in a snake order with the better first-game result placing first, and no wall breaker.",
	"Stand-in: all tables are ranked": "All tables are ranked together by result (three-player winner, then rematch or two-player winner, then the eliminated), then squares.",
	"Stand-in: players are asked one by one in an order": "Players are asked one by one in an order that changes every round, and each may declare or pass.",
	"Stand-ins: the block set": "The block set is four number blocks and three operator blocks. The tower is evaluated left to right, and every target can be built in 2 or 3 moves. A tie for last or first is broken by seat order, and the match lasts at most 30 rounds.",
	"Stand-ins: the arrangement is kept": "The arrangement is kept for every match, and numbers shown in earlier matches stay public.",
	"Stand-ins: the show gave no number range": "Numbers are 1 to 26, each used once. There are four colours and four suits (circle, star, square, triangle), and each puzzle has exactly one answer.",
	"Each round the selector marks three empty points": "Each round the selector marks any three empty points.",
	"Stand-ins: board size 15": "The board is 15 by 15, each table plays one game, bids have no time limit, and a leftover seat sits out.",
}
## a sentence still holding one of these after FIX is dropped
const NOTE := ["tand-in", "not printed", "not aired", "was not stated", "natural reading", "season-holding", "official diagram", "amu", "the show did not", "the show said", "the aired", "this engine", "bot match", "Genius bots", "(not "]

static func sentences(t: String) -> Array:
	var out: Array = []
	var cur := ""
	for k in t.length():
		cur += t[k]
		if t[k] == "." and k + 2 < t.length() and t[k + 1] == " " and t[k + 2] != t[k + 2].to_lower():
			out.append(cur.strip_edges()); cur = ""
	if cur.strip_edges() != "": out.append(cur.strip_edges())
	return out

static func fix(s: String) -> String:
	for k in FIX:
		if s.begins_with(k): return FIX[k]
	for w in NOTE:
		if s.contains(w): return ""
	return s

static func clean(lines: Array) -> Array:
	var out: Array = []
	for p in lines:
		var parts: Array = []
		for s in sentences(str(p)):
			var f := fix(str(s))
			if f != "": parts.append(f)
		if not parts.is_empty(): out.append(" ".join(parts))
	return out

## Host intro: cleaned INTRO then RULES, kept to about BUDGET words (the full text stays in the rulebook),
## with no single line longer than MAXLINE words.
const BUDGET := 230
const MAXLINE := 45
static func wc(s: String) -> int:
	return s.split(" ", false).size()

static func intro(E) -> Array:
	var out: Array = []
	var used := 0
	var full := false
	for src in [E.INTRO, E.RULES]:
		for p in clean(src):
			if full: break
			var cur := ""
			for s in sentences(str(p)):
				var n := wc(s)
				if n > 60: continue
				if used + n > BUDGET and used > 0:
					full = true; break
				if cur != "" and wc(cur) + n > MAXLINE:
					out.append(cur); cur = ""
				cur = (cur + " " + s).strip_edges()
				used += n
			if cur != "": out.append(cur)
	return out
