import { describe, expect, it } from "vitest"
import { beats, strikeOf, target } from "./duel_arena_replay"

describe("the playback of a revealed turn", () => {
  it.each([
    [0, 1],
    [2, 2],
    [4, 3],
  ])("strikes from slot %i at slot %i", (slot, aimed) => {
    expect(target(slot)).toBe(aimed)
  })

  it("lands the new cards slot by slot, then strikes column by column, then settles", () => {
    const played = beats(
      [
        { side: "mine", slot: 2 },
        { side: "theirs", slot: 2 },
        { side: "theirs", slot: 1 },
      ],
      [
        { side: "mine", slot: 2 },
        { side: "theirs", slot: 0 },
      ],
    )

    expect(played.map((beat) => (beat.kind === "arrive" ? `${beat.spot.side}${beat.spot.slot}` : beat.kind))).toEqual([
      "theirs1",
      "theirs2",
      "mine2",
      "strike",
      "strike",
      "settle",
    ])
    expect(played[3]).toEqual({
      kind: "strike",
      column: 0,
      strikers: [{ side: "theirs", slot: 0 }],
      struck: [{ side: "mine", slot: 1 }],
    })
  })

  it("spreads a strike over a second one and an answer, and lets what it kills fall with the last", () => {
    const edgeCard = { side: "mine", slot: 0, twice: true, answered: true } as const
    const played = beats([], [edgeCard, { side: "theirs", slot: 1 }])

    expect(played.map((beat) => (beat.kind === "strike" ? beat.round : beat.kind))).toEqual([
      "first",
      "again",
      "answer",
      undefined,
      "settle",
    ])
    expect(strikeOf(played, edgeCard)).toBe(2)
  })

  it("plays the arrival powers in the order they fired before the strikes, the upkeep after them", () => {
    const played = beats(
      [{ side: "mine", slot: 2 }],
      [{ side: "mine", slot: 2 }],
      [
        { cause: 9, spot: { side: "mine", slot: 3 }, upkeep: true },
        { cause: 4, spot: { side: "theirs", slot: 1 }, upkeep: false },
        { cause: 0, spot: { side: "mine", slot: 2 }, upkeep: false },
      ],
    )

    expect(played.map((beat) => (beat.kind === "power" ? beat.cause : beat.kind))).toEqual([
      "arrive",
      0,
      4,
      "strike",
      9,
      "settle",
    ])
  })

  it("scores the plans after the arrival powers and before the strikes", () => {
    const power = { cause: 0, spot: { side: "mine" as const, slot: 2 }, upkeep: false }

    expect(beats([], [{ side: "mine", slot: 2 }], [power], true).map((beat) => beat.kind)).toEqual([
      "power",
      "plan",
      "strike",
      "settle",
    ])
  })

  it("lets the two edge cards of a column strike each in its turn, the opponent's first", () => {
    const played = beats(
      [],
      [
        { side: "mine", slot: 0 },
        { side: "theirs", slot: 0 },
      ],
    )

    expect(played.filter((beat) => beat.kind === "strike").map((beat) => beat.strikers)).toEqual([
      [{ side: "theirs", slot: 0 }],
      [{ side: "mine", slot: 0 }],
    ])
  })
})
