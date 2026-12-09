export type Choice = "auction" | "entrust"

export type Picked = Readonly<{ choice: Choice | null; start: string; duration: string }>

export type WantedTableState = Readonly<{
  picked: Readonly<Record<string, Picked>>
  drawn: Readonly<Record<string, Picked>>
}>

// What the dock shows, as the server worked it out for the choices on the table.
export type Totals = Readonly<{
  now: number
  entrusted: number
  listed: number
  listedGross: number
  listedCommission: number
  listedAmount: number
  stamps: number
  allEntrust: number
  over: number
  overTitles: readonly string[]
  overSlots: number
}>

export function start(picked: Readonly<Record<string, Picked>>): WantedTableState {
  return { picked, drawn: picked }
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

// A choice, a price or a duration moved away from what the table drew.
export function pending(state: WantedTableState): boolean {
  return Object.keys(state.picked).some((ref) => {
    const now = state.picked[ref]
    const drawn = state.drawn[ref]
    return now?.choice !== drawn?.choice || now?.start !== drawn?.start || now?.duration !== drawn?.duration
  })
}
