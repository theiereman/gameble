import { describe, expect, it } from "vitest"
import cases from "../../../test/fixtures/files/lanes_duel_cases.json"
import {
  figure,
  fill,
  hasRoom,
  laneCardPlaces,
  litSegments,
  pluralForm,
  projectedLead,
  refusal,
  signed,
  type Turn,
} from "./duel_lanes"

describe("the places of a side's cards in a lane", () => {
  it("ranks them from the left, each knowing how many there are", () => {
    expect(laneCardPlaces(3)).toEqual([
      { rank: 1, count: 3 },
      { rank: 2, count: 3 },
      { rank: 3, count: 3 },
    ])
  })

  it("places nothing on an empty side", () => {
    expect(laneCardPlaces(0)).toEqual([])
  })
})

type Role = "challenger" | "opponent"
type Placed = { card: number; lane: number }

const { values } = cases
const other = (role: Role): Role => (role === "challenger" ? "opponent" : "challenger")

function* boardsBeforeEachReveal(example: (typeof cases.turns)[number]) {
  const lanes: Record<Role, number[][]> = { challenger: [[], [], []], opponent: [[], [], []] }
  const worn: Record<Role, Map<number, number>> = { challenger: new Map(), opponent: new Map() }
  const decks = { challenger: example.challenger, opponent: example.opponent }
  const left = (role: Role, card: number) =>
    decks[role][card].defence * values.defence_weight - (worn[role].get(card) ?? 0)
  const totals = (role: Role, lane: number) => ({
    attack: lanes[role][lane].reduce((sum, card) => sum + decks[role][card].attack, 0),
    defence: lanes[role][lane].reduce((sum, card) => sum + left(role, card), 0),
  })

  for (const reveal of example.reveals) {
    const placements = reveal.placements as Record<Role, Placed[] | null>
    const turnFor = (role: Role): Turn => ({
      budget: 99,
      spent: 0,
      mostCards: values.most_cards_a_turn,
      lanePlaces: values.lane_places,
      lanes: [0, 1, 2].map((lane) => ({
        number: lane + 1,
        count: lanes[role][lane].length,
        mine: totals(role, lane),
        theirs: totals(other(role), lane),
      })),
      hand: (placements[role] ?? []).map(({ card }) => ({
        index: card,
        attack: decks[role][card].attack,
        defence: decks[role][card].defence * values.defence_weight,
        cost: 0,
      })),
    })
    yield { reveal, placements, turnFor }

    for (const role of ["challenger", "opponent"] as Role[]) {
      for (const { card, lane } of placements[role] ?? []) lanes[role][lane - 1].push(card)
    }
    for (const struck of reveal.lanes) {
      for (const role of ["challenger", "opponent"] as Role[]) {
        for (const { card, before, after } of struck.wear[role] as { card: number; before: number; after: number }[]) {
          worn[role].set(card, (worn[role].get(card) ?? 0) + before - after)
          if (after === 0) lanes[role] = lanes[role].map((held) => held.filter((kept) => kept !== card))
        }
      }
    }
  }
}

describe("a lane's figure against the shared worked turns", () => {
  let compared = 0

  it.each(cases.turns)("$name", (example) => {
    for (const { reveal, placements, turnFor } of boardsBeforeEachReveal(example)) {
      for (const role of ["challenger", "opponent"] as Role[]) {
        const layout = (placements[role] ?? []).map(({ card, lane }) => ({ index: card, lane }))
        reveal.lanes.forEach((struck, position) => {
          if ((placements[other(role)] ?? []).some((placed) => placed.lane === position + 1)) return
          compared++
          const expected = struck.dealt[role] - struck.dealt[other(role)]
          expect(figure(turnFor(role), layout, position + 1)).toBe(expected)
        })
      }
    }
  })

  it("compares lanes the other side leaves alone", () => {
    expect(compared).toBeGreaterThan(10)
  })
})

const turn: Turn = {
  budget: 20,
  spent: 0,
  mostCards: 3,
  lanePlaces: 3,
  lanes: [
    { number: 1, count: 3, mine: { attack: 3, defence: 6 }, theirs: { attack: 0, defence: 0 } },
    { number: 2, count: 0, mine: { attack: 0, defence: 0 }, theirs: { attack: 4, defence: 6 } },
    { number: 3, count: 0, mine: { attack: 0, defence: 0 }, theirs: { attack: 0, defence: 0 } },
  ],
  hand: [
    { index: 3, attack: 5, defence: 4, cost: 7 },
    { index: 4, attack: 6, defence: 4, cost: 8 },
    { index: 5, attack: 9, defence: 6, cost: 13 },
    { index: 6, attack: 1, defence: 2, cost: 2 },
  ],
}

describe("refusing a placement", () => {
  const three = [3, 4, 6].map((index) => ({ index, lane: 2 }))

  it("refuses a fourth card before a full lane or the budget", () => {
    expect(refusal(turn, three, 5, 1)).toBe("turn_full")
  })

  it("refuses a full lane before the budget", () => {
    expect(refusal(turn, [{ index: 5, lane: 2 }], 4, 1)).toBe("lane_full")
    expect(refusal(turn, [{ index: 5, lane: 2 }], 4, 2)).toBe("over_budget")
    expect(refusal(turn, [], 4, 2)).toBeNull()
  })

  it("has no room with full lanes, dear cards or an empty hand", () => {
    expect(hasRoom(turn)).toBe(true)
    expect(hasRoom({ ...turn, hand: [] })).toBe(false)
    expect(hasRoom({ ...turn, budget: 1 })).toBe(false)
    expect(hasRoom({ ...turn, lanes: turn.lanes.map((lane) => ({ ...lane, count: 3 })) })).toBe(false)
  })
})

describe("the words and the score of a preview", () => {
  it("projects the lead from every lane's figure", () => {
    expect(projectedLead(turn, [{ index: 5, lane: 2 }], -1)).toBe(-1 + 3 + 3 + 0)
    expect(litSegments(45)).toEqual({ lead: 30, trail: 0 })
    expect(litSegments(-2)).toEqual({ lead: 0, trail: 2 })
  })

  it("signs figures, fills templates and picks a plural form", () => {
    expect([signed(0), signed(3), signed(-2)]).toEqual(["0", "+3", "−2"])
    expect(fill("%mine% and %other%", { mine: "$&" })).toBe("$& and %other%")
    expect([0, 1, 4].map(pluralForm)).toEqual(["zero", "one", "other"])
  })
})
