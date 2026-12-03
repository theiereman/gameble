import { describe, expect, it } from "vitest"
import { costAfter, costOf, placesOf, refusalFor, type Card, type Places } from "./deck_editor"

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
const places: Places = [doom, quake, null, null, null, null, null, null]

describe("deck editor rules", () => {
  it("sums the cost of the filled places", () => {
    expect(costOf(places)).toBe(88)
    expect(costAfter(places, 0, quakeLater)).toBe(17)
  })

  it("refuses what passes the budget and a game already held elsewhere", () => {
    expect(refusalFor(places, 1, heavy, 90)).toBe("too_expensive")
    expect(refusalFor(places, 0, quakeLater, 90)).toBe("game_in_deck")
    expect(refusalFor(places, 1, quakeLater, 90)).toBeNull()
    expect(refusalFor(places, 2, card("small:1", "small", 2), 90)).toBeNull()
  })

  it("names the cards an answer holds, or none when one is unknown", () => {
    const known = new Map([[doom.ref, doom]])
    expect(placesOf(["doom:1", null], known)).toEqual([doom, null])
    expect(placesOf(["quake:1"], known)).toBeNull()
  })
})
