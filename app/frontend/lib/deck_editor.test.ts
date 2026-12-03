import { describe, expect, it } from "vitest"
import {
  addRefusal,
  costOf,
  entryLook,
  inserted,
  moved,
  placesOf,
  removed,
  type Card,
  type Formation,
} from "./deck_editor"

const card = (ref: string, game: string, cost: number): Card => ({
  ref,
  game,
  title: ref,
  cost,
  attack: cost,
  defence: 0,
  rarity: "common",
})
const doom = card("doom:1", "doom", 80)
const quake = card("quake:1", "quake", 8)
const quakeLater = card("quake:2", "quake", 9)
const heavy = card("heavy:1", "heavy", 20)
const small = card("small:1", "small", 2)
const formation: Formation = [doom, quake]

describe("deck editor rules", () => {
  it("packs the line-up from place 1, the empty places after it", () => {
    expect(placesOf(formation)).toEqual([doom, quake, null, null, null, null, null, null])
    expect(costOf(placesOf(formation))).toBe(88)
  })

  it("inserts at a place shifting the later cards, takes one out, and moves one", () => {
    expect(inserted(formation, 1, small)).toEqual([doom, small, quake])
    expect(removed(formation, 0)).toEqual([quake])
    expect(moved([doom, quake, small], 0, 2)).toEqual([quake, small, doom])
    expect(moved([doom, quake, small], 2, 0)).toEqual([small, doom, quake])
  })

  it("never holds more than eight cards", () => {
    const full = Array.from({ length: 8 }, (_, index) => card(`game${index}:1`, `game${index}`, 1))
    expect(inserted(full, 0, small)).toBe(full)
    expect(addRefusal(full, small)).toBe("full")
  })

  it("refuses a game already held, and stamps a card that would pass the budget", () => {
    expect(addRefusal(formation, quakeLater)).toBe("game_in_deck")
    expect(addRefusal(formation, small)).toBeNull()
    expect(entryLook(formation, heavy, 90)).toEqual({ refusal: "too_expensive", over: 18 })
    expect(entryLook(formation, quakeLater, 90).refusal).toBe("game_in_deck")
    expect(entryLook(formation, small, 90)).toEqual({ refusal: null, over: 0 })
  })
})
