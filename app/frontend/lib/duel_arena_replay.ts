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
  if (target(column) === column) return [strike(strikers)]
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

// A card that falls this turn leaves right after the last strike it takes part in or is killed by (a splash from the
// next column comes later), so it never strikes once gone.
export function lastStrike(queue: Beat[], spot: Spot, killer?: Spot): number {
  const same = (one: Spot | undefined) => (other: Spot) => other.side === one?.side && other.slot === one.slot
  const touches = queue.map(
    (beat) =>
      beat.kind === "strike" &&
      ([...beat.strikers, ...beat.struck].some(same(spot)) || beat.strikers.some(same(killer))),
  )
  return touches.lastIndexOf(true)
}

export function duration(beat: Beat): number {
  return BEAT_MS[beat.kind]
}
