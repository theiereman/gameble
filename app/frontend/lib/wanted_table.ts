import { amountOf, received } from "./listing_form"

export type Choice = "auction" | "entrust"

export type Picked = Readonly<{ choice: Choice | null; start: string; duration: string }>

// One line as the server drew it: `orders` are the prices of the orders that would back its auction.
export type WantedLine = Readonly<{
  ref: string
  title: string
  copies: number
  value: number
  minimum: number
  stamp: number
  average: number | null
  orders: readonly number[]
}>

export type WantedTableState = Readonly<{
  lines: readonly WantedLine[]
  picked: Readonly<Record<string, Picked>>
  drawn: Readonly<Record<string, Picked>>
  capLeft: number
  basisPoints: number
  available: number
  saleRoom: number
}>

export type Totals = Readonly<{
  now: number
  entrusted: number
  listed: number
  listedGross: number
  listedAmount: number
  stamps: number
  allEntrust: number
  over: number
  overTitles: readonly string[]
  overSlots: number
}>

export function start(
  lines: readonly WantedLine[],
  picked: Readonly<Record<string, Picked>>,
  {
    capLeft,
    basisPoints,
    available,
    saleRoom,
  }: Pick<WantedTableState, "capLeft" | "basisPoints" | "available" | "saleRoom">,
): WantedTableState {
  return { lines, picked, drawn: picked, capLeft, basisPoints, available, saleRoom }
}

type CapWalk = { left: number }

// The operation's cap rule: copies counted in table order, a copy that does not fit is skipped and a cheaper one may pass.
function fitting(walk: CapWalk, copies: number, value: number): number {
  const fits = value > 0 ? Math.min(copies, Math.floor(walk.left / value)) : copies
  walk.left -= fits * value
  return fits
}

function auctionAt(price: number, line: WantedLine): Picked {
  return { choice: "auction", start: String(Math.max(price, line.minimum)), duration: "" }
}

// An auction at the lowest order's price converts every order; CONFIER only when the stamps cannot be paid
// or no sale slot is left, and the copies fit the cap.
function prefillOf(line: WantedLine, walk: CapWalk, funds: number, room: number): Picked {
  const refused = line.stamp * line.copies > funds || line.copies > room
  if (refused && line.copies * line.value <= walk.left) return { choice: "entrust", start: "", duration: "" }
  return auctionAt(line.orders.length > 0 ? Math.min(...line.orders) : (line.average ?? line.minimum), line)
}

// Every line without a choice takes the Prefill rule; a typed price is never overwritten.
export function prefill(state: WantedTableState): WantedTableState {
  const walk = { left: state.capLeft }
  let funds = state.available
  let room = state.saleRoom
  const picked: Record<string, Picked> = {}
  for (const line of state.lines) {
    const current = state.picked[line.ref] ?? { choice: null, start: "", duration: "" }
    let next = current
    if (current.choice === null) {
      const rule = prefillOf(line, walk, funds, room)
      next = { ...current, choice: rule.choice, start: current.start.trim() === "" ? rule.start : current.start }
    }
    if (next.choice === "auction") {
      funds -= line.stamp * line.copies
      room -= line.copies
    } else {
      funds += fitting(walk, line.copies, line.value) * line.value
    }
    picked[line.ref] = next
  }
  return { ...state, picked, drawn: picked }
}

function update(state: WantedTableState, ref: string, change: Partial<Picked>): WantedTableState {
  const current = state.picked[ref]
  if (!current) return state
  const next = { ...current, ...change }
  if (next.choice === current.choice && next.start === current.start && next.duration === current.duration) return state
  return { ...state, picked: { ...state.picked, [ref]: next } }
}

export function choose(state: WantedTableState, ref: string, choice: Choice): WantedTableState {
  return update(state, ref, { choice })
}

export function setStart(state: WantedTableState, ref: string, start: string): WantedTableState {
  return update(state, ref, { start })
}

export function setDuration(state: WantedTableState, ref: string, duration: string): WantedTableState {
  return update(state, ref, { duration })
}

function startingPrice(start: string): bigint {
  const price = amountOf(start)
  return price === null || price <= 0n || price > BigInt(Number.MAX_SAFE_INTEGER) ? 0n : price
}

export function totals(state: WantedTableState): Totals {
  const walk = { left: state.capLeft }
  let now = 0
  let entrusted = 0
  let listed = 0
  let listedGross = 0
  let listedAmount = 0
  let stamps = 0
  let over = 0
  const overTitles: string[] = []
  for (const line of state.lines) {
    const { choice, start: typed } = state.picked[line.ref] ?? { choice: null, start: "" }
    if (choice === "auction") {
      const price = startingPrice(typed)
      listed += line.copies
      listedGross += Number(price) * line.copies
      listedAmount += Number(received(price, state.basisPoints)) * line.copies
      stamps += line.stamp * line.copies
      continue
    }
    if (choice !== "entrust") continue
    const fits = fitting(walk, line.copies, line.value)
    if (fits < line.copies) {
      over += line.copies - fits
      overTitles.push(line.title)
    }
    entrusted += fits
    now += fits * line.value
  }
  const all = { left: state.capLeft }
  const allEntrust = state.lines.reduce((sum, line) => sum + fitting(all, line.copies, line.value) * line.value, 0)
  const overSlots = Math.max(listed - state.saleRoom, 0)
  return { now, entrusted, listed, listedGross, listedAmount, stamps, allEntrust, over, overTitles, overSlots }
}

// A choice, a price or a duration moved away from what the table drew.
export function pending(state: WantedTableState): boolean {
  return state.lines.some((line) => {
    const now = state.picked[line.ref]
    const drawn = state.drawn[line.ref]
    return now?.choice !== drawn?.choice || now?.start !== drawn?.start || now?.duration !== drawn?.duration
  })
}
