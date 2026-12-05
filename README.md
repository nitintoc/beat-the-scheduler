# Beat the Scheduler

A small browser game about the job shop scheduling problem, the puzzle behind production and capacity planning on every high-mix shop floor.

**Play:** https://nitintoc.github.io/beat-the-scheduler/

## How to play

- Every part has a route, for example Lathe → Mill → Drill.
- Tap a part to drop its next step onto its machine. Hover to preview where it lands.
- A step starts only when both the part and the machine are free.
- Finish every part as early as you can.

Each level gives up to three stars: one for finishing, two for beating a simple dispatching rule, three for matching the best possible plan. Finish a level to unlock the next one.

## Levels

| # | Level | Parts × machines | Simple rule | Best possible |
| --- | --- | --- | --- | --- |
| 1 | First steps | 2 × 2 | 8 h | 8 h |
| 2 | Two machines | 3 × 2 | 8 h | 7 h |
| 3 | Three in a row | 3 × 3 | 14 h | 12 h |
| 4 | The bottleneck | 4 × 3 | 22 h | 19 h |
| 5 | Workshop | 4 × 4 | 28 h | 25 h |
| 6 | Busy week | 5 × 4 | 34 h | 30 h |
| 7 | Full house | 5 × 5 | 39 h | 35 h |
| 8 | The 1963 classic | 6 × 6 | 61 h | 55 h |

The final level is the 6 × 6 instance from Fisher & Thompson (1963). Every "best possible" value was computed and proven optimal with Google OR-Tools CP-SAT.

## About

Built by Nitin Augustine at [RemFoundry](https://remfoundry.com): scheduling built specifically for high-mix, low-volume shop floors.

The game is a single `index.html` file with no build step.
