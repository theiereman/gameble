import { describe, expect, it } from "vitest"
import type { Card } from "./deck_editor"
import { statsOf } from "./deck_stats"

const card = (ref: string, attack: number, defence: number, cost: number): Card => ({
  ref,
  game: ref,
  title: ref,
  rarity: "rare",
  attack,
  defence,
  cost,
})

describe("deck stats", () => {
  it("counts the cards, sums their cost and spreads their values", () => {
    const stats = statsOf([card("a", 9, 1, 10), card("b", 3, 5, 9), null, card("c", 6, 2, 10), null])
    expect(stats).toMatchObject({ count: 3, cost: 29 })
    expect(stats.spread.attack).toEqual([0, 0, 1, 0, 0, 1, 0, 0, 1, 0])
    expect(stats.spread.cost[8]).toBe(2)
  })

  it("gives an empty deck no card and no cost", () => {
    expect(statsOf([null, null])).toMatchObject({ count: 0, cost: 0 })
  })
})
