import { describe, expect, it } from "vitest"
import clock from "../../domains/game/app/models/game/duel_clock.rb?raw"
import { forgetWatched, markWatched, pace, planStage, unwatched, type StageTurn, type Step } from "./duel_lanes_stage"

const lane = (mine: number, theirs: number, cards = 2) => ({ cards, mine, theirs })
const turn: StageTurn = {
  drops: 2,
  lanes: [lane(4, 0), lane(10, 0, 1), lane(0, 0, 0)],
  worn: true,
  out: true,
  drawn: 2,
}
// Three cards a side in every lane, each at the most attack a turn's budget buys.
const worst: StageTurn = {
  drops: 3,
  lanes: [lane(60, 60, 6), lane(60, 60, 6), lane(60, 60, 6)],
  worn: true,
  out: true,
  drawn: 3,
}

const kinds = (steps: Step[]) => steps.map((step) => step.kind)
const times = (steps: Step[], kind: Step["kind"]) => steps.filter((step) => step.kind === kind).map((step) => step.at)
const flashes = (steps: Step[]) =>
  steps
    .filter((step) => step.kind === "land" || (step.kind === "hit" && step.mine + step.theirs > 0))
    .map((step) => step.at)
const busiestSecond = (moments: number[]) =>
  Math.max(...moments.map((from) => moments.filter((at) => at >= from && at < from + 1000).length))

describe("the timeline of a revealed turn", () => {
  it("reveals, strikes the lanes with cards left to right, then wears, lets the out cards leave and draws", () => {
    const steps = planStage(turn, false)

    expect(times(steps, "drop")).toEqual([260, 500])
    expect(times(steps, "land")).toEqual([520, 760])
    expect(times(steps, "frame")).toEqual([1220, times(steps, "frame")[1]])
    expect(steps.filter((step) => step.kind === "hit").map((step) => step.lane)).toEqual([1, 2])
    expect(kinds(steps).slice(-4)).toEqual(["wear", "leave", "draw", "end"])
    expect(times(steps, "wear")[0]).toBeGreaterThan(Math.max(...times(steps, "score")))
    expect(times(steps, "leave")[0] - times(steps, "wear")[0]).toBe(700)
  })

  it("lands the player's blow before the other's", () => {
    const sides = planStage({ ...turn, lanes: [lane(3, 5)] }, false)
      .filter((step) => step.kind === "score")
      .map((step) => step.side)

    expect(sides).toEqual(["mine", "theirs"])
  })

  it("gives a point 12 to 40ms", () => {
    expect([pace(1), pace(20), pace(100)]).toEqual([40, 20, 12])
  })

  it("never flashes more than three times in a second, over several turns", () => {
    for (const played of [turn, worst, { ...worst, lanes: [lane(1, 0), lane(1, 0), lane(0, 1)] }]) {
      const steps = planStage(played, false)
      const end = times(steps, "end")[0]
      const twice = [...flashes(steps), ...flashes(steps).map((at) => at + end)]

      expect(busiestSecond(twice)).toBeLessThanOrEqual(3)
    }
  })

  it("keeps only still beats when motion is reduced, the lanes half a second apart", () => {
    const steps = planStage(turn, true)

    expect(new Set(kinds(steps))).toEqual(
      new Set(["figures", "frame", "score", "unframe", "wear", "leave", "draw", "end"]),
    )
    expect(times(steps, "frame")).toEqual([460, 960])
    expect(steps.every((step) => step.kind !== "score" || step.pace === 0)).toBe(true)
  })

  it("never runs longer than the clock allows for it", () => {
    const allowed = Number(/TURN_STAGING = (\d+)\.seconds/.exec(clock)![1]) * 1000

    expect(times(planStage(worst, false), "end")[0]).toBeLessThanOrEqual(allowed)
  })

  it("plays a duel's turn once in a page", () => {
    forgetWatched("A")
    expect(unwatched("A", 1)).toBe(true)
    markWatched("A", 1)

    expect([unwatched("A", 1), unwatched("A", 2), unwatched("B", 1)]).toEqual([false, true, true])
  })
})
