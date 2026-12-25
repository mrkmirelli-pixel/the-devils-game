# Bot analysis (v7.1)

Tournament setup (`--logic-test --tourney`, `--tourney-g`): one test seat runs policy X against a field of policy Y, six players. The test seat rotates through all seats and seeds vary. Baseline for an equal field: 16.7% first place, +0.67 Pieces.
Small samples (18-30 games per cell), so treat the numbers as rough.

| Match | Test policy | Field | First % | Pieces | Verdict |
|---|---|---|---|---|---|
| Gavel (same temperament) | naive | old Genius | 93.3 | +2.93 | old bot badly exploitable: identical thinkers collide |
| Gavel (same temperament) | random | old Genius | 93.3 | +2.90 | same flaw |
| Gavel (mixed temperaments) | naive | old Genius | 77.8 | +2.78 | still exploitable in the real seating |
| Gavel (mixed) | naive | **QRE Genius (new)** | 11.1 | +1.11 | fixed: seeded quantal-response mixing |
| Gavel (mixed) | random | QRE Genius | 5.6 | +0.17 | |
| Gavel (mixed) | trained table | QRE Genius | 55.6 | +2.39 | table still beats QRE (gap); a field of tables is itself exploitable (random won 100%) |
| Recall | trained table | old Genius | 3.3 | +0.50 | table weaker than the old model-based bidder: kept old |
| Recall | naive | old Genius | 6.7 | -0.40 | old bot solid |
| Recall | random | old Genius | 0.0 | -0.73 | |
| Ledger | naive | old Genius | 0.0 | -0.53 | old deduction bot near-optimal vs baselines |
| Ledger | random | old Genius | 0.0 | -0.83 | |
| Last Stone (cage) | - | - | - | - | exact Nash equilibrium (Shapley value iteration + LP, data/cage_eq.json): exploitability 0 by construction |
| Pairs | - | - | - | - | exact best response to predicted plans (memoised search) |

Trained data: `data/gavel_tab.json` (6 KB) and `data/recall_tab.json` (40 KB), from fictitious-play self-play in Python. The trainers were deleted after training to save space. Only the Gavel QRE change is live in Genius play.
Not analysed (budget): Tally, Perfect Lie, Exchange, Courier, Inside Job.

## Bias audit (`--logic-test --audit`)
Mark's seat is played by a bot, and every seat uses the same temperament. Win rate per seat should be about 12.5%.
- Before the fixes (n=100): Mark 14%, Theo 25%, Ines 3%. Lower seats did better in the Courier, Ledger, Perfect Lie and Recall.
- After the fixes (n=200, fresh seeds): Mark 11.0, Theo 11.5, Amara 19.5, Kang 11.5, Ines 11.0, Jun 8.0, Callum 13.0, Priya 14.5. Chi-square 12.8 with 7 degrees of freedom (p about 0.08), so no significant seat effect remains.
- Fixed:
  - The twist role went to Mark 20% of the time; now every seat is equally likely.
  - Lies only counted against Mark; they are now tracked for every player and used by every bot rule and juror.
  - Tie-breaks used seat number (ranking, cage pick, exile rows, Ledger, Recall, Courier and Pairs rankings, Recall bid ties, Gavel and Inside Job); they now use a seeded rotation.
  - Perfect Lie and Exchange priority always started at seat 0; it is now seeded.
  - The Courier guaranteed Mark an inspector turn; removed.
  - The Exchange steered a bot's trade offer to Mark; removed.
- Kept on purpose: the lower difficulties give Mark 5 or 6 starting Pieces and bot slips; Genius has none. Claims, confrontations and threats only apply to Mark, because only Mark talks to the bots.
