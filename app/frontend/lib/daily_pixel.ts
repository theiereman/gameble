export const MISS_TONE_MS = 700
export const ROLL_MS = 700
export const SHAKE_MS = 420
export const VIBRATION_MS = 80
const REFRESH_PERIOD_MS = 60_000
const REFRESH_LAG_MS = 250

export type Snapshot = { attempts: number; misses: number; finished: boolean; puzzle: string }

export type Watch = { puzzle: string; finished: boolean }

export type Tone = "miss" | "clock"

export type State = {
  snapshot: Snapshot | null
  missed: boolean
  figures: Record<string, string>
}

export type Motion = { reduced: boolean; canVibrate: boolean }

export type Reaction = { shake: boolean; vibrate: boolean }

export type FigureReaction = { tone: Tone; roll: boolean; from: string }

export type DigitRoll = { position: number; from: number; to: number }

export function initialState(): State {
  return { snapshot: null, missed: false, figures: {} }
}

export function receive(state: State, snapshot: Snapshot): State {
  const missed = state.snapshot !== null && snapshot.misses > state.snapshot.misses
  return { ...state, snapshot, missed }
}

export function settle(state: State): State {
  return state.missed ? { ...state, missed: false } : state
}

export function reactionToMiss(state: State, motion: Motion): Reaction {
  if (!state.missed || motion.reduced) return { shake: false, vibrate: false }
  return { shake: true, vibrate: motion.canVibrate }
}

export function figureShown(
  state: State,
  key: string,
  text: string,
  motion: Motion,
): { state: State; reaction: FigureReaction | null } {
  const previous = state.figures[key]
  const next = { ...state, figures: { ...state.figures, [key]: text } }
  if (previous === undefined || previous === text) return { state: next, reaction: null }
  return { state: next, reaction: { tone: state.missed ? "miss" : "clock", roll: !motion.reduced, from: previous } }
}

export function untilNextRefresh(nowMs: number): number {
  return REFRESH_PERIOD_MS - (nowMs % REFRESH_PERIOD_MS) + REFRESH_LAG_MS
}

export function justOpened(wasOpen: boolean, isOpen: boolean): boolean {
  return !wasOpen && isOpen
}

export function screenStale(snapshot: Snapshot | null, watch: Watch): boolean {
  return (snapshot?.puzzle ?? "") !== watch.puzzle || (snapshot?.finished ?? false) !== watch.finished
}

export function digitRolls(from: string, to: string): DigitRoll[] {
  const before = from.padStart(to.length, "0")
  const rolls: DigitRoll[] = []
  let position = 0
  for (let index = 0; index < to.length; index++) {
    if (!isDigit(to[index])) continue
    if (isDigit(before[index]) && before[index] !== to[index]) {
      rolls.push({ position, from: Number(before[index]), to: Number(to[index]) })
    }
    position += 1
  }
  return rolls
}

export function rollFrames(from: number, to: number): Keyframe[] {
  return [{ transform: `translateY(-${from * 10}%)` }, { transform: `translateY(-${to * 10}%)` }]
}

function isDigit(character: string): boolean {
  return character >= "0" && character <= "9"
}
