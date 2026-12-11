export type StageSide = "mine" | "theirs"
export type StageLane = { cards: number; mine: number; theirs: number }
export type StageTurn = { drops: number; lanes: StageLane[]; worn: boolean; out: boolean; drawn: number }

export type Step = { at: number } & (
  | { kind: "settle" | "figures" | "wear" | "leave" | "draw" | "end" }
  | { kind: "drop" | "land"; card: number }
  | { kind: "frame" | "windup" | "dash" | "back" | "unframe"; lane: number }
  | { kind: "hit"; lane: number; mine: number; theirs: number }
  | { kind: "spark"; lane: number; side: StageSide }
  | { kind: "score"; lane: number; side: StageSide; amount: number; pace: number }
)

export const SETTLE_MS = 180
export const DROP_MS = 260
export const DROP_GAP_MS = 240
export const FIRST_STRIKE_MS = 460
export const FRAME_MS = 120
export const WINDUP_MS = 110
export const DASH_MS = 150
export const STOP_MS = 90
export const BACK_MS = 200
export const SPARK_MS = 220
export const SECOND_BLOW_MS = 120
export const BLOW_LANE_MS = 1190
export const QUIET_LANE_MS = 710
export const REDUCED_LANE_MS = 500
export const WEAR_MS = 700
export const CLOSE_UP_MS = 240
export const DRAW_MS = 200
export const SHAKE_MS = 460
export const FLASH_MS = 160
export const SCREEN_FLASH_MS = 300
export const HEAVY_BLOW = 10

export const pace = (amount: number): number => Math.max(12, Math.min(40, Math.round(400 / amount)))

const SIDES: StageSide[] = ["mine", "theirs"]

function opening(turn: StageTurn, steps: Step[]): number {
  steps.push({ at: 0, kind: "settle" })
  let landed = SETTLE_MS
  for (let card = 0; card < turn.drops; card++) {
    const at = DROP_MS + card * DROP_GAP_MS
    landed = at + DROP_MS
    steps.push({ at, kind: "drop", card }, { at: landed, kind: "land", card })
  }
  steps.push({ at: landed, kind: "figures" })
  return landed + FIRST_STRIKE_MS
}

function strike(lane: number, dealt: StageLane, start: number, steps: Step[]): number {
  const hit = start + FRAME_MS + WINDUP_MS + DASH_MS
  const back = hit + STOP_MS
  steps.push(
    { at: start, kind: "frame", lane },
    { at: start + FRAME_MS, kind: "windup", lane },
    { at: start + FRAME_MS + WINDUP_MS, kind: "dash", lane },
    { at: hit, kind: "hit", lane, mine: dealt.mine, theirs: dealt.theirs },
    { at: back, kind: "back", lane },
    { at: back, kind: "unframe", lane },
  )
  let free = back
  let counted = 0
  for (const side of SIDES) {
    const amount = dealt[side]
    if (amount === 0) continue
    const landing = free + SPARK_MS
    steps.push(
      { at: free, kind: "spark", lane, side },
      { at: landing, kind: "score", lane, side, amount, pace: pace(amount) },
    )
    counted = landing + amount * pace(amount)
    free = counted + SECOND_BLOW_MS
  }
  return counted ? Math.max(start + BLOW_LANE_MS, counted + 100) : start + QUIET_LANE_MS
}

function jump(lane: number, dealt: StageLane, start: number, steps: Step[]): number {
  steps.push({ at: start, kind: "frame", lane })
  for (const side of SIDES) {
    if (dealt[side] > 0) steps.push({ at: start, kind: "score", lane, side, amount: dealt[side], pace: 0 })
  }
  steps.push({ at: start + REDUCED_LANE_MS, kind: "unframe", lane })
  return start + REDUCED_LANE_MS
}

function wear(turn: StageTurn, start: number, steps: Step[]): number {
  if (!turn.worn && !turn.out) return start
  steps.push({ at: start, kind: "wear" })
  const held = start + WEAR_MS
  if (!turn.out) return held
  steps.push({ at: held, kind: "leave" })
  return held + CLOSE_UP_MS
}

export function planStage(turn: StageTurn, reduced: boolean): Step[] {
  const steps: Step[] = []
  let time = FIRST_STRIKE_MS
  if (reduced) steps.push({ at: 0, kind: "figures" })
  else time = opening(turn, steps)
  turn.lanes.forEach((lane, index) => {
    if (lane.cards > 0) time = (reduced ? jump : strike)(index + 1, lane, time, steps)
  })
  time = wear(turn, time, steps)
  if (turn.drawn > 0) {
    steps.push({ at: time, kind: "draw" })
    time += DRAW_MS
  }
  steps.push({ at: time, kind: "end" })
  return steps.sort((one, other) => one.at - other.at)
}

const watched = new Map<string, number>()

export const unwatched = (token: string, turn: number): boolean => turn > (watched.get(token) ?? 0)

export const markWatched = (token: string, turn: number): void => void watched.set(token, turn)

export const forgetWatched = (token: string): void => void watched.delete(token)
