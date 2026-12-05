# Beat the Scheduler

A two-minute puzzle game about planning a machine shop. You are the new planner at Hartmann Precision: put each part's next step on its machine, work around breakdowns, late castings and rush orders, and try to beat Otto the foreman's whiteboard rule and find the perfect plan.

**Play:** https://nitintoc.github.io/beat-the-scheduler/

## Levels

Every "perfect plan" was found by Google OR-Tools CP-SAT and verified by replaying it through the game's own simulator. Otto's rule = earliest start first, ties to the rush part, then the part with the most work left.

| # | Level | Size | Otto | Perfect |
|---|---|---|---|---|
| 1 | First Shift | 2 parts × 2 machines | 8 h | 8 h |
| 2 | Otto's Whiteboard | 3 parts × 2 machines | 8 h | 7 h |
| 3 | Third Machine | 3 parts × 3 machines | 14 h | 12 h |
| 4 | Service Day | 3 parts × 3 machines | 18 h | 15 h |
| 5 | Late Casting | 4 parts × 3 machines | 21 h | 20 h |
| 6 | Line-Down | 4 parts × 4 machines | 28 h | 27 h |
| 7 | Bad Monday | 5 parts × 4 machines | 37 h | 30 h |
| 8 | The Grinder | 5 parts × 5 machines | 39 h | 35 h |
| 9 | The Big Order | 6 parts × 5 machines | 39 h | 36 h |
| 10 | The 1963 Classic | 6 parts × 6 machines | 61 h | 55 h |

Level 10 is Fisher & Thompson's ft06 benchmark (1963).

## Leaderboard and analytics (optional)

Off until you fill `SUPA` at the top of the script in `index.html`.

1. Create a Supabase project in an EU region (Frankfurt).
2. Run `supabase.sql` in the SQL editor.
3. Paste the project URL and the public anon key into `const SUPA={url:'',key:''}`.

Scores are re-simulated on the server, so a submitted score must come from a valid move sequence. Analytics are anonymous per page view (no cookies, no stored ID); the leaderboard is opt-in.

Made by [RemFoundry](https://remfoundry.com): scheduling for high-mix, low-volume shop floors.
