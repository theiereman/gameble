import { describe, expect, it } from "vitest"
import { coverageOfCards, coverageRulesOf } from "./deck_coverage"

const RULES = { gapBelow: 90, goodFrom: 75, manyAt: 3 }
const card = (release: number | null) => ({ popularity: 50, rating: 50, release, discovery: 50, circulation: 50 })

describe("coverageOfCards", () => {
  it("takes each call's strongest card, a low call reading the percentile's complement", () => {
    const [high, low] = coverageOfCards(["release-high", "release-low"], [card(95.4), card(20)], RULES)

    expect(high).toEqual({ call: "release-high", best: 95, gap: false, many: false })
    expect(low).toEqual({ call: "release-low", best: 80, gap: true, many: false })
  })

  it("counts a call as an advantage from three good cards, and as a gap with no card or none strong enough", () => {
    expect(coverageOfCards(["release-high"], [card(80), card(75), card(76)], RULES)[0]).toMatchObject({
      many: true,
      gap: true,
    })
    expect(coverageOfCards(["release-high"], [card(80), card(74.9), card(76)], RULES)[0]).toMatchObject({ many: false })
    expect(coverageOfCards(["release-high"], [], RULES)[0]).toEqual({
      call: "release-high",
      best: null,
      gap: true,
      many: false,
    })
    expect(coverageOfCards(["release-high"], [card(null)], RULES)[0]).toMatchObject({ best: null, gap: true })
    expect(coverageOfCards(["release-high"], [card(99.8)], RULES)[0]).toMatchObject({ best: 99, gap: false })
  })
})

describe("coverageRulesOf", () => {
  it("reads the server's thresholds and nothing else", () => {
    expect(coverageRulesOf(RULES)).toEqual(RULES)
    expect(coverageRulesOf({ gapBelow: 90 })).toBeNull()
    expect(coverageRulesOf(null)).toBeNull()
  })
})
