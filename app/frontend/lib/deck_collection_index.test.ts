import { describe, expect, it } from "vitest"
import { entriesFromIndex } from "./deck_collection_index"

const STATS = ["popularity", "rating", "release", "discovery", "circulation"]

describe("entriesFromIndex", () => {
  it("reads each row as a card, its label, availability and trump from its kind, its game from its ref", () => {
    const index = {
      stats: STATS,
      kinds: [
        ["S1, Trump · Release", "available", "release"],
        ["S2, Stats on Monday", "unranked", ""],
      ],
      cards: [
        ["half-life-2:1", "Half-Life 2", 0, 62.5, 50, 30, 50, null, "▲ Pop.", "Popularity up to 62"],
        ["myst:2", "Myst", 1, null, null, null, null, null],
      ],
    }

    expect(entriesFromIndex(index)).toEqual([
      {
        ref: "half-life-2:1",
        game: "half-life-2",
        title: "Half-Life 2",
        label: "Half-Life 2, S1, Trump · Release",
        availability: "available",
        percentiles: { popularity: 62.5, rating: 50, release: 30, discovery: 50, circulation: null },
        trump: "release",
        movesText: "▲ Pop.",
        movesSentence: "Popularity up to 62",
      },
      {
        ref: "myst:2",
        game: "myst",
        title: "Myst",
        label: "Myst, S2, Stats on Monday",
        availability: "unranked",
        percentiles: { popularity: null, rating: null, release: null, discovery: null, circulation: null },
        trump: "",
        movesText: "",
        movesSentence: "",
      },
    ])
  })

  it("reads nothing from a missing or broken index", () => {
    expect(entriesFromIndex(null)).toEqual([])
    expect(entriesFromIndex({ stats: STATS, kinds: [] })).toEqual([])
    expect(entriesFromIndex({ stats: STATS, kinds: [], cards: ["myst:2"] })).toEqual([])
  })
})
