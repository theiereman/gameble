import { describe, expect, it } from "vitest"
import { turnLine } from "./deck_sheet"

const strings = {
  turnOne: "Turn 1 · budget %{budget}",
  turnPairs: {
    zero: "no pair of %{all} can be placed together",
    one: "%{count} pair of %{all} can be placed together",
    other: "%{count} pairs of %{all} can be placed together",
  },
  turnTrios: { zero: "no trio", one: "%{count} trio", other: "%{count} trios" },
  turnAlone: { one: "%{count} card can only be placed alone", other: "%{count} cards can only be placed alone" },
}

describe("turn line", () => {
  it("counts the pairs and the trios the first turn's budget allows", () => {
    expect(turnLine([4, 4, 4, 4], 20, strings)).toBe(
      "Turn 1 · budget 20 · 6 pairs of 6 can be placed together · 4 trios",
    )
  })

  it("ends with the cards that fit with no other", () => {
    expect(turnLine([19, 10, 10], 20, strings)).toBe(
      "Turn 1 · budget 20 · 1 pair of 3 can be placed together · no trio · 1 card can only be placed alone",
    )
  })

  it("stays empty until the deck holds two cards", () => {
    expect(turnLine([4], 20, strings)).toBe("")
  })
})
