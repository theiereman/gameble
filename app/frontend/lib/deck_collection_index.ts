import type { Percentiles } from "./deck_collection_order"
import type { Availability, Entry } from "./deck_editor"

type Index = { stats: unknown[]; kinds: unknown[][]; cards: unknown[][] }

const AVAILABILITIES: readonly string[] = ["available", "unranked", "reserved"]

const text = (value: unknown): string => (typeof value === "string" ? value : "")

const gameOf = (ref: string): string => ref.slice(0, Math.max(ref.lastIndexOf(":"), 0))

function isIndex(value: unknown): value is Index {
  if (typeof value !== "object" || value === null) return false
  const { stats, kinds, cards } = value as Partial<Index>
  return (
    Array.isArray(stats) && Array.isArray(kinds) && Array.isArray(cards) && [...kinds, ...cards].every(Array.isArray)
  )
}

export function entriesFromIndex(index: unknown): Entry[] {
  if (!isIndex(index)) return []
  const { stats, kinds, cards } = index
  return cards.map((row) => {
    const [ref = "", title = ""] = row.map(text)
    const kind = row[2]
    const [tail = "", availability = "", trump = ""] = (typeof kind === "number" ? (kinds[kind] ?? []) : []).map(text)
    const values = row.slice(3, 3 + stats.length)
    const [movesText = "", movesSentence = ""] = row.slice(3 + stats.length).map(text)
    const percentiles: Percentiles = Object.fromEntries(
      stats.map((stat, at) => {
        const value = values[at]
        return [text(stat), typeof value === "number" ? value : null]
      }),
    )
    return {
      ref,
      game: gameOf(ref),
      title,
      label: `${title}, ${tail}`,
      availability: (AVAILABILITIES.includes(availability) ? availability : "unranked") as Availability,
      percentiles,
      trump,
      movesText,
      movesSentence,
    }
  })
}
