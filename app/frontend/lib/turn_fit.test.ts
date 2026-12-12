import { describe, expect, it } from "vitest"
import cases from "../../../test/fixtures/files/lanes_duel_cases.json"
import { turnFit } from "./turn_fit"

const firstTurn = cases.values.turn_budgets[0]!
const costs = cases.prices.map((price) => price.cost).sort((a, b) => a - b)

describe("what the first turn lets a deck do", () => {
  it("counts every pair and trio of the cheapest cards of the rules when they all fit", () => {
    const cheapest = costs.slice(0, 8)
    expect(Math.max(...cheapest) * 3).toBeLessThanOrEqual(firstTurn)
    expect(turnFit(cheapest, firstTurn)).toEqual({ pairs: 28, all: 28, trios: 56, alone: 0 })
  })

  it("counts none of the dearest cards of the rules, each fitting alone", () => {
    const dearest = costs.slice(-4)
    expect(turnFit(dearest, firstTurn)).toEqual({ pairs: 0, all: 6, trios: 0, alone: 4 })
  })

  it("counts the pairs that fit among mixed costs against the first turn's budget", () => {
    const fit = turnFit([16, 12, 8, 4, 4], firstTurn)
    expect(fit.all).toBe(10)
    expect(fit.pairs).toBe(8)
    expect(fit.trios).toBe(2)
    expect(fit.alone).toBe(0)
  })

  it("finds a card that fits with no other", () => {
    expect(turnFit([19, 10, 10], firstTurn).alone).toBe(1)
  })

  it("counts nothing for fewer than two cards", () => {
    expect(turnFit([5], firstTurn)).toEqual({ pairs: 0, all: 0, trios: 0, alone: 1 })
    expect(turnFit([], firstTurn)).toEqual({ pairs: 0, all: 0, trios: 0, alone: 0 })
  })
})
