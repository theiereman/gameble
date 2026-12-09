import { describe, expect, it } from "vitest"
import {
  costAfter,
  costOf,
  inserted,
  mayRemove,
  placesOf,
  pointsOver,
  refusal,
  removed,
  replaced,
  type Card,
  type Formation,
  type Rules,
} from "./deck_editor"

const card = (ref: string, game: string, cost: number): Card => ({
  ref,
  game,
  title: ref,
  cost,
  attack: cost,
  defence: 1,
  rarity: "common",
})

const rules: Rules = { budget: 85, places: 12, required: 8, turnBudget: 20 }
const doom = card("doom:1", "doom", 80)
const quake = card("quake:1", "quake", 4)
const quakeLater = card("quake:2", "quake", 5)
const heavy = card("heavy:1", "heavy", 20)
const small = card("small:1", "small", 1)
const formation: Formation = [doom, quake]

describe("deck editor rules", () => {
  it("keeps the deck dearest first and the empty places after", () => {
    expect(inserted(formation, small, rules).map((held) => held.ref)).toEqual(["doom:1", "quake:1", "small:1"])
    expect(inserted([quake], doom, rules).map((held) => held.ref)).toEqual(["doom:1", "quake:1"])
    expect(placesOf(formation, rules)).toHaveLength(12)
    expect(
      placesOf(formation, rules)
        .slice(2)
        .every((place) => place === null),
    ).toBe(true)
  })

  it("adds up to the last place and no further", () => {
    const full = Array.from({ length: 12 }, (_, at) => card(`g${at}:1`, `g${at}`, 1))
    expect(inserted(full, small, rules)).toBe(full)
    expect(refusal(full, small, rules)).toBe("full")
  })

  it("refuses a card whose game the deck holds, except in the place of that game's card", () => {
    expect(refusal(formation, quakeLater, rules)).toBe("game_in_deck")
    expect(refusal(formation, quakeLater, rules, 1)).toBeNull()
    expect(refusal(formation, quakeLater, rules, 0)).toBe("game_in_deck")
  })

  it("refuses an addition or a swap that passes the budget, and says the cost the deck would have", () => {
    expect(costAfter(formation, heavy, null)).toBe(104)
    expect(refusal(formation, heavy, rules)).toBe("too_expensive")
    expect(refusal(formation, heavy, rules, 0)).toBeNull()
    expect(costAfter(formation, heavy, 0)).toBe(24)
    expect(refusal(formation, small, rules)).toBeNull()
  })

  it("swaps a card for another in the same place count, sorted again", () => {
    expect(replaced(formation, 0, small).map((held) => held.ref)).toEqual(["quake:1", "small:1"])
    expect(costOf(replaced(formation, 0, small))).toBe(5)
  })

  it("removes a card only while the deck holds more than the required cards", () => {
    const eight = Array.from({ length: 8 }, (_, at) => card(`g${at}:1`, `g${at}`, 1))
    expect(mayRemove(eight, rules)).toBe(false)
    expect(mayRemove([...eight, small], rules)).toBe(true)
    expect(removed(formation, 0)).toEqual([quake])
  })
})

describe("a deck over the budget", () => {
  const over: Formation = [card("a:1", "a", 50), card("b:1", "b", 40), card("c:1", "c", 3)]

  it("counts the points to remove", () => {
    expect(pointsOver(over, rules)).toBe(8)
    expect(pointsOver(formation, rules)).toBe(0)
  })

  it("takes a swap that lowers the cost while still over, and refuses one that does not", () => {
    expect(refusal(over, card("d:1", "d", 45), rules, 0)).toBeNull()
    expect(refusal(over, card("d:1", "d", 50), rules, 0)).toBe("too_expensive")
    expect(refusal(over, card("d:1", "d", 60), rules, 0)).toBe("too_expensive")
  })

  it("refuses an addition", () => {
    expect(refusal(over, small, rules)).toBe("too_expensive")
  })
})
