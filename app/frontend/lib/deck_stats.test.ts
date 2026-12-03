import { describe, expect, it } from "vitest"
import type { Card } from "./deck_editor"
import { averageStats, landingOf, statsOf, withCard } from "./deck_stats"

const card = (ref: string, attack: number, defence: number): Card => ({
  ref,
  game: ref,
  title: ref,
  rarity: "rare",
  attack,
  defence,
  cost: attack + defence,
})
const reference = { attack: 5, defence: 3 }

describe("deck stats", () => {
  it("reads the duel figures of the deck against the average card", () => {
    const stats = statsOf([card("a", 9, 1), card("b", 3, 5), null, card("c", 6, 2), null, null, null, null], reference)
    expect(stats).toMatchObject({ count: 3, cost: 26, defence: 8 / 3 })
    expect(stats.hit).toBeCloseTo((9 / 12 + 3 / 6 + 6 / 9) / 3)
    expect(stats.dodge).toBeCloseTo((1 / 6 + 5 / 10) / 2)
    expect(stats.damage).toBeCloseTo(((9 / 12) * 6 + 0 + (6 / 9) * 3) / 3)
    expect(stats.riposte).toBeCloseTo(((3 / 12) * 4 + 0 + (3 / 9) * 3) / 3)
    expect(stats.spread.attack).toEqual([0, 0, 1, 0, 0, 1, 0, 0, 1, 0])
    expect(stats.spread.cost[6]).toBe(2)
  })

  it("gives an empty deck zeros and the average deck the reference", () => {
    expect(statsOf([null, null], reference).hit).toBe(0)
    expect(averageStats(reference).defence).toBe(3)
  })

  it("lands a card on the chosen place, else the first empty one", () => {
    const full = [card("a", 1, 1), card("b", 1, 1)]
    expect(landingOf([full[0]!, null, null], null)).toBe(1)
    expect(landingOf(full, null)).toBeNull()
    expect(landingOf(full, 0)).toBe(0)
    expect(withCard(full, 1, card("c", 2, 2))[1]?.ref).toBe("c")
  })
})
