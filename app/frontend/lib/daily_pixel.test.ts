import { describe, expect, it } from "vitest"
import {
  digitRolls,
  figureShown,
  initialState,
  justOpened,
  reactionToMiss,
  receive,
  screenStale,
  settle,
  untilNextRefresh,
  type Motion,
  type Snapshot,
} from "./daily_pixel"

const full: Motion = { reduced: false, canVibrate: true }
const snapshot = (misses: number, finished = false, puzzle = "today"): Snapshot => ({
  attempts: misses,
  misses,
  finished,
  puzzle,
})

describe("the daily pixel state", () => {
  it("does not take the first snapshot for a miss", () => {
    expect(receive(initialState(), snapshot(2)).missed).toBe(false)
  })

  it("sees a miss when the misses grew, and settles it", () => {
    const missed = receive(receive(initialState(), snapshot(1)), snapshot(2))

    expect(missed.missed).toBe(true)
    expect(settle(missed).missed).toBe(false)
  })

  it("sees no miss when the misses are the same", () => {
    expect(receive(receive(initialState(), snapshot(1)), snapshot(1)).missed).toBe(false)
  })

  it("shakes and vibrates on a miss", () => {
    const missed = receive(receive(initialState(), snapshot(0)), snapshot(1))

    expect(reactionToMiss(missed, full)).toEqual({ shake: true, vibrate: true })
  })

  it("shakes without vibrating where the browser cannot", () => {
    const missed = receive(receive(initialState(), snapshot(0)), snapshot(1))

    expect(reactionToMiss(missed, { reduced: false, canVibrate: false })).toEqual({ shake: true, vibrate: false })
  })

  it("neither shakes nor vibrates under reduced motion", () => {
    const missed = receive(receive(initialState(), snapshot(0)), snapshot(1))

    expect(reactionToMiss(missed, { reduced: true, canVibrate: true })).toEqual({ shake: false, vibrate: false })
  })

  it("does not react to a miss that did not happen", () => {
    expect(reactionToMiss(receive(initialState(), snapshot(0)), full)).toEqual({ shake: false, vibrate: false })
  })
})

describe("the figures", () => {
  it("remembers the first text without rolling", () => {
    expect(figureShown(initialState(), "legendary", "3 %", full).reaction).toBeNull()
  })

  it("does not roll a figure that did not change", () => {
    const first = figureShown(initialState(), "legendary", "3 %", full).state

    expect(figureShown(first, "legendary", "3 %", full).reaction).toBeNull()
  })

  it("rolls with the miss tone when a miss changed it", () => {
    const first = figureShown(initialState(), "legendary", "3 %", full).state
    const missed = receive(receive(first, snapshot(0)), snapshot(1))

    expect(figureShown(missed, "legendary", "2 %", full).reaction).toEqual({ tone: "miss", roll: true, from: "3 %" })
  })

  it("rolls with the clock tone when only the clock changed it", () => {
    const first = figureShown(initialState(), "rare", "4 %", full).state

    expect(figureShown(first, "rare", "3,9 %", full).reaction).toEqual({ tone: "clock", roll: true, from: "4 %" })
  })

  it("keeps the tone but does not roll under reduced motion", () => {
    const reduced: Motion = { reduced: true, canVibrate: true }
    const first = figureShown(initialState(), "legendary", "3 %", reduced).state
    const missed = receive(receive(first, snapshot(0)), snapshot(1))

    expect(figureShown(missed, "legendary", "2 %", reduced).reaction).toEqual({
      tone: "miss",
      roll: false,
      from: "3 %",
    })
  })

  it("keeps each figure on its own key", () => {
    const first = figureShown(initialState(), "rare", "4 %", full).state

    expect(figureShown(first, "epic", "1 %", full).reaction).toBeNull()
  })
})

describe("the digits that roll", () => {
  it("rolls each digit that changed, counted among the digits only", () => {
    expect(digitRolls("12,50", "09,75")).toEqual([
      { position: 0, from: 1, to: 0 },
      { position: 1, from: 2, to: 9 },
      { position: 2, from: 5, to: 7 },
      { position: 3, from: 0, to: 5 },
    ])
  })

  it("leaves a digit that did not change", () => {
    expect(digitRolls("76,00", "76,00")).toEqual([])
    expect(digitRolls("76,00", "75,00")).toEqual([{ position: 1, from: 6, to: 5 }])
  })
})

describe("the refresh", () => {
  it("waits for the next minute", () => {
    expect(untilNextRefresh(120_000 + 15_000)).toBe(45_250)
  })
})

describe("when the open screen is stale", () => {
  it("is fresh while the puzzle and the finished state are those the server reports", () => {
    expect(screenStale(snapshot(2), { puzzle: "today", finished: false })).toBe(false)
    expect(screenStale(snapshot(5, true), { puzzle: "today", finished: true })).toBe(false)
  })

  it("is stale once the puzzle changed, as at the reset", () => {
    expect(screenStale(snapshot(2), { puzzle: "tomorrow", finished: false })).toBe(true)
    expect(screenStale(snapshot(5, true), { puzzle: "tomorrow", finished: false })).toBe(true)
  })

  it("is stale once the game was finished elsewhere", () => {
    expect(screenStale(snapshot(2), { puzzle: "today", finished: true })).toBe(true)
  })

  it("is stale when a puzzle appears on a screen that had none, and fresh while there is still none", () => {
    expect(screenStale(null, { puzzle: "today", finished: false })).toBe(true)
    expect(screenStale(null, { puzzle: "", finished: false })).toBe(false)
  })
})

describe("the dialog opening", () => {
  it("is an opening only when it was closed and is now open", () => {
    expect(justOpened(false, true)).toBe(true)
    expect(justOpened(true, true)).toBe(false)
    expect(justOpened(true, false)).toBe(false)
    expect(justOpened(false, false)).toBe(false)
  })
})
