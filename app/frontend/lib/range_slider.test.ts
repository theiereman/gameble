// @vitest-environment happy-dom
import { describe, expect, it } from "vitest"
import { isRangeAtBound, orderThumbs, spanOf } from "./range_slider"

const thumb = (name: string, value: string): HTMLInputElement =>
  Object.assign(document.createElement("input"), { type: "range", name, min: "2", max: "16", value })

describe("a two-thumb range", () => {
  it("orders the values of thumbs that crossed, once released", () => {
    const low = thumb("min_cost", "12")
    const high = thumb("max_cost", "9")
    orderThumbs(low, high)
    expect([low.value, high.value]).toEqual(["9", "12"])
  })

  it("limits nothing while a thumb stands at its own end", () => {
    expect(isRangeAtBound(thumb("min_cost", "2"))).toBe(true)
    expect(isRangeAtBound(thumb("max_cost", "16"))).toBe(true)
    expect(isRangeAtBound(thumb("min_cost", "16"))).toBe(false)
    expect(isRangeAtBound(thumb("max_cost", "2"))).toBe(false)
  })

  it("measures the span from the lower thumb to the higher one", () => {
    expect(spanOf(thumb("min_cost", "2"), thumb("max_cost", "9"))).toEqual({ from: 0, to: 0.5 })
    expect(spanOf(thumb("min_cost", "16"), thumb("max_cost", "9"))).toEqual({ from: 0.5, to: 1 })
  })
})
