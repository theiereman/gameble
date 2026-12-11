// @vitest-environment happy-dom
import { describe, expect, it } from "vitest"
import { isRangeAtBound, spanOf, stopAtOtherThumb } from "./range_slider"

const thumb = (name: string, value: string): HTMLInputElement =>
  Object.assign(document.createElement("input"), { type: "range", name, min: "2", max: "16", value })

describe("a two-thumb range", () => {
  it("stops the thumb moved at the other one", () => {
    const low = thumb("min_cost", "12")
    const high = thumb("max_cost", "9")
    stopAtOtherThumb(low, high, low)
    expect([low.value, high.value]).toEqual(["9", "9"])

    low.value = "6"
    high.value = "3"
    stopAtOtherThumb(low, high, high)
    expect([low.value, high.value]).toEqual(["6", "6"])
  })

  it("limits nothing while a thumb stands at its own end", () => {
    expect(isRangeAtBound(thumb("min_cost", "2"))).toBe(true)
    expect(isRangeAtBound(thumb("max_cost", "16"))).toBe(true)
    expect(isRangeAtBound(thumb("min_cost", "16"))).toBe(false)
    expect(isRangeAtBound(thumb("max_cost", "2"))).toBe(false)
  })

  it("measures the span, and puts the low thumb on top past the middle", () => {
    expect(spanOf(thumb("min_cost", "2"), thumb("max_cost", "9"))).toEqual({ from: 0, to: 0.5, lowOnTop: false })
    expect(spanOf(thumb("min_cost", "16"), thumb("max_cost", "16"))).toEqual({ from: 1, to: 1, lowOnTop: true })
  })
})
