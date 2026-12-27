import { describe, expect, it } from "vitest"
import { PILE_CURVES, flightLength, flightTimes, valueAt } from "./booster_card_curves"

describe("valueAt", () => {
  const straight = [{ at: [0, 0], after: [20, 20] }, { at: [60, 60], before: [-20, -20] }, { at: [100, 60] }] as const

  it("passes through every point and follows the handles between them", () => {
    expect(valueAt(straight, 0)).toBeCloseTo(0)
    expect(valueAt(straight, 30)).toBeCloseTo(0.3)
    expect(valueAt(straight, 60)).toBeCloseTo(0.6)
  })

  it("holds the last point past its end", () => {
    expect(valueAt(straight, 500)).toBe(0.6)
  })
})

describe("the pile's flight", () => {
  it("brings the card all the way, at its size, flat and straight", () => {
    const end = flightLength(PILE_CURVES)

    expect(end).toBe(600)
    expect(Object.values(PILE_CURVES).map((curve) => valueAt(curve, end))).toEqual([0, 1, 1, 1, 0])
  })

  it("draws the impact itself, so the knock keeps its edge", () => {
    expect(flightTimes(PILE_CURVES)).toContain(378)
  })
})
