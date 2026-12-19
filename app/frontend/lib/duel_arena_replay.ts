export type Side = "mine" | "theirs"
export type Spot = { side: Side; slot: number }
export type Beat =
  | { kind: "arrive"; spot: Spot }
  | { kind: "summon" }
  | { kind: "strike"; column: number; strikers: Spot[]; struck: Spot[] }
  | { kind: "settle" }

const LAST_SLOT = 4
const BEAT_MS = { arrive: 520, summon: 450, strike: 1150, settle: 900 } as const

export function foe(side: Side): Side {
  return side === "mine" ? "theirs" : "mine"
}

export function target(slot: number): number {
  if (slot === 0) return 1
  if (slot === LAST_SLOT) return LAST_SLOT - 1
  return slot
}

// The order a revealed turn is shown in: the new cards land one at a time, slot by slot, then every column strikes
// from left to right, then the fallen cards leave.
export function beats(arrivals: Spot[], fighters: Spot[]): Beat[] {
  const landing = [...arrivals].sort((a, b) => a.slot - b.slot || (a.side === "theirs" ? -1 : 1))
  const columns = [...new Set(fighters.map((spot) => spot.slot))].sort((a, b) => a - b)
  return [
    ...landing.map((spot): Beat => ({ kind: "arrive", spot })),
    { kind: "summon" },
    ...columns.map((column): Beat => {
      const strikers = fighters.filter((spot) => spot.slot === column)
      return {
        kind: "strike",
        column,
        strikers,
        struck: strikers.map((spot) => ({ side: foe(spot.side), slot: target(column) })),
      }
    }),
    { kind: "settle" },
  ]
}

export function duration(beat: Beat): number {
  return BEAT_MS[beat.kind]
}
