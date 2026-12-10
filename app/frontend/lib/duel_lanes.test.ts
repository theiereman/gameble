import { describe, expect, it } from "vitest"
import { laneCardPlaces } from "./duel_lanes"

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
