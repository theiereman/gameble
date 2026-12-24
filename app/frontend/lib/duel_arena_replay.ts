export type Side = "mine" | "theirs"
export type Spot = { side: Side; slot: number }
export type Power = { cause: number; spot: Spot; upkeep: boolean }
export type Beat =
  | { kind: "arrive"; spot: Spot }
  | { kind: "power"; cause: number; spot: Spot }
  | { kind: "strike"; column: number; strikers: Spot[]; struck: Spot[] }
  | { kind: "settle" }

const LAST_SLOT = 4
const BEAT_MS = { arrive: 520, power: 1500, strike: 1440, settle: 1300 } as const

export function foe(side: Side): Side {
  return side === "mine" ? "theirs" : "mine"
}

export function target(slot: number): number {
  if (slot === 0) return 1
  if (slot === LAST_SLOT) return LAST_SLOT - 1
  return slot
}

export function edge(slot: number): boolean {
  return target(slot) !== slot
}

// The order a revealed turn is shown in: the new cards land one at a time, slot by slot, their powers play in the
// order they fired, every column strikes from left to right (an edge card on its own), the powers acting each turn play, then the fallen leave.
export function beats(arrivals: Spot[], fighters: Spot[], powers: Power[] = []): Beat[] {
  const landing = [...arrivals].sort((a, b) => a.slot - b.slot || (a.side === "theirs" ? -1 : 1))
  const columns = [...new Set(fighters.map((spot) => spot.slot))].sort((a, b) => a - b)
  return [
    ...landing.map((spot): Beat => ({ kind: "arrive", spot })),
    ...played(powers, false),
    ...columns.flatMap((column) =>
      volleys(
        fighters.filter((spot) => spot.slot === column),
        column,
      ),
    ),
    ...played(powers, true),
    { kind: "settle" },
  ]
}

// Two cards facing each other strike together; the edge cards aim one step inward, so each strikes in its turn.
function volleys(strikers: Spot[], column: number): Beat[] {
  const strike = (together: Spot[]): Beat => ({
    kind: "strike",
    column,
    strikers: together,
    struck: together.map((spot) => ({ side: foe(spot.side), slot: target(column) })),
  })
  if (!edge(column)) return [strike(strikers)]
  return [...strikers]
    .sort((a, b) => (a.side === "theirs" ? -1 : 1) - (b.side === "theirs" ? -1 : 1))
    .map((spot) => strike([spot]))
}

function played(powers: Power[], upkeep: boolean): Beat[] {
  return powers
    .filter((power) => power.upkeep === upkeep)
    .sort((a, b) => a.cause - b.cause)
    .map(({ cause, spot }) => ({ kind: "power", cause, spot }))
}

export function strikeOf(queue: Beat[], striker: Spot): number {
  return queue.findIndex(
    (beat) =>
      beat.kind === "strike" && beat.strikers.some((spot) => spot.side === striker.side && spot.slot === striker.slot),
  )
}

export function duration(beat: Beat): number {
  return BEAT_MS[beat.kind]
}
