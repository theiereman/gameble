export type Side = "mine" | "theirs"
export type Spot = { side: Side; slot: number; twice?: boolean; answered?: boolean }
export type Power = { cause: number; spot: Spot; upkeep: boolean }
// A strike takes several beats when its card strikes again, or when the card an edge one struck hits it back: whatever it
// kills falls in the last of them.
export type Round = "first" | "again" | "answer"
export type Beat =
  | { kind: "arrive"; spot: Spot }
  | { kind: "power"; cause: number; spot: Spot }
  | { kind: "plan" }
  | { kind: "strike"; column: number; strikers: Spot[]; struck: Spot[]; round?: Round; more?: boolean }
  | { kind: "settle" }
  | { kind: "end" }

const LAST_SLOT = 4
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
// order they fired, strategy cards score their plans, every column strikes from left to right (an edge card on its own), the powers acting each turn play, then the fallen leave.
export function beats(arrivals: Spot[], fighters: Spot[], powers: Power[] = [], planned = false): Beat[] {
  const landing = [...arrivals].sort((a, b) => a.slot - b.slot || (a.side === "theirs" ? -1 : 1))
  const columns = [...new Set(fighters.map((spot) => spot.slot))].sort((a, b) => a - b)
  return [
    ...landing.map((spot): Beat => ({ kind: "arrive", spot })),
    ...played(powers, false),
    ...(planned ? [{ kind: "plan" } as const] : []),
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
  const strike = (together: Spot[]): Beat[] => {
    const struck = together.map((spot) => ({ side: foe(spot.side), slot: target(column) }))
    const beat = { kind: "strike", column, strikers: together, struck } as const
    const rounds: Round[] = ["first"]
    if (together.some((spot) => spot.twice)) rounds.push("again")
    if (together.some((spot) => spot.answered)) rounds.push("answer")
    if (rounds.length === 1) return [beat]
    return rounds.map((round, index) => ({ ...beat, round, more: index < rounds.length - 1 }))
  }
  if (!edge(column)) return strike(strikers)
  return [...strikers]
    .sort((a, b) => (a.side === "theirs" ? -1 : 1) - (b.side === "theirs" ? -1 : 1))
    .flatMap((spot) => strike([spot]))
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
      beat.kind === "strike" &&
      !beat.more &&
      beat.strikers.some((spot) => spot.side === striker.side && spot.slot === striker.slot),
  )
}
