import { describe, expect, it } from "vitest"
import { affordable, canStillPlay, cardOn, energyLeft, place, planFor, refusal, slotOf, unplace } from "./duel_arena"

const open = new Set([1, 2, 3])

describe("duel arena plan", () => {
  it("places a card on an open free slot and spends its energy", () => {
    const plan = place(planFor(4, 5), { index: 0, slot: 2, cost: 3 }, open)

    expect(slotOf(plan, 0)).toBe(2)
    expect(cardOn(plan, 2)).toBe(0)
    expect(energyLeft(plan)).toBe(1)
  })

  it.each([
    ["a closed slot", { index: 1, slot: 0, cost: 1 }, "closed"],
    ["a taken slot", { index: 1, slot: 2, cost: 1 }, "taken"],
    ["a card over the energy left", { index: 1, slot: 3, cost: 2 }, "too_expensive"],
  ] as const)("refuses %s", (_case, pick, expected) => {
    const plan = place(planFor(4, 5), { index: 0, slot: 2, cost: 3 }, open)

    expect(refusal(plan, pick, open)).toBe(expected)
    expect(place(plan, pick, open)).toBe(plan)
  })

  it("refuses a card past the most a turn holds", () => {
    const plan = place(planFor(8, 1), { index: 0, slot: 1, cost: 1 }, open)

    expect(refusal(plan, { index: 1, slot: 2, cost: 1 }, open)).toBe("full")
  })

  it("moves a placed card to another slot and gives its energy back when it leaves", () => {
    const moved = place(
      place(planFor(3, 5), { index: 0, slot: 1, cost: 3 }, open),
      { index: 0, slot: 3, cost: 3 },
      open,
    )

    expect(slotOf(moved, 0)).toBe(3)
    expect(cardOn(moved, 1)).toBeUndefined()
    expect(affordable(moved, 3, 0)).toBe(true)
    expect(energyLeft(unplace(moved, 0))).toBe(3)
  })

  it.each([
    ["a card fits the energy and a slot is free", [{ index: 1, cost: 1 }], open, true],
    ["every card left costs too much", [{ index: 1, cost: 2 }], open, false],
    ["no open slot is free", [{ index: 1, cost: 1 }], new Set([2]), false],
    ["the hand is empty", [], open, false],
  ])("knows whether the turn has a move left when %s", (_case, hand, slots, expected) => {
    const plan = place(planFor(4, 5), { index: 0, slot: 2, cost: 3 }, open)

    expect(canStillPlay(plan, [{ index: 0, cost: 3 }, ...hand], slots)).toBe(expected)
  })
})
