# Beat the Scheduler

A small browser game about the job shop scheduling problem, the puzzle behind production and capacity planning on every high-mix shop floor.

**Play:** https://nitintoc.github.io/beat-the-scheduler/

## How to play

- Every part has a route, for example Lathe → Mill → Drill.
- Tap a part to put its next step on its machine.
- A step starts only when both the part and the machine are free.
- Finish every part as early as you can.

Then compare your finish time with two opponents: a simple dispatching rule, and a constraint solver that has proven the best possible answer.

## Puzzles

| Puzzle | Size | Simple rule | Best possible |
| --- | --- | --- | --- |
| Warm-up | 3 parts × 3 machines | 8 h | 8 h |
| Workshop | 4 × 4 | 42 h | 38 h |
| The 1963 classic | 6 × 6 (Fisher & Thompson, 1963) | 61 | 55 |

The best possible values were computed and proven optimal with Google OR-Tools CP-SAT.

## About

Built by Nitin Augustine at [RemFoundry](https://remfoundry.com): scheduling built specifically for high-mix, low-volume shop floors.

The game is a single `index.html` file with no build step.
