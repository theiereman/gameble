import { describe, expect, it } from "vitest"
import { beats, target } from "./duel_arena_replay"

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
      "summon",
      "strike",
      "strike",
      "settle",
    ])
    expect(played[4]).toEqual({
      kind: "strike",
      column: 0,
      strikers: [{ side: "theirs", slot: 0 }],
      struck: [{ side: "mine", slot: 1 }],
    })
  })
})
