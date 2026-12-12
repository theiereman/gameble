export type LaneCardPlace = { rank: number; count: number }

export function laneCardPlaces(count: number): LaneCardPlace[] {
  return Array.from({ length: count }, (_, index) => ({ rank: index + 1, count }))
}

export const SCORE_SEGMENTS = 30

export type Fighters = { attack: number; defence: number }
export type Lane = { number: number; count: number; mine: Fighters; theirs: Fighters }
export type HandCard = { index: number; attack: number; defence: number; cost: number }
export type Placement = { index: number; lane: number }
export type Turn = {
  budget: number
  spent: number
  mostCards: number
  lanePlaces: number
  lanes: Lane[]
  hand: HandCard[]
}
export type Refusal = "turn_full" | "lane_full" | "over_budget"

const cardOf = (turn: Turn, index: number): HandCard => turn.hand.find((card) => card.index === index)!

export function spentWith(turn: Turn, layout: Placement[]): number {
  return layout.reduce((sum, placed) => sum + cardOf(turn, placed.index).cost, turn.spent)
}

export const remaining = (turn: Turn, layout: Placement[]): number => turn.budget - spentWith(turn, layout)

export function overBudget(turn: Turn, layout: Placement[], index: number): boolean {
  return cardOf(turn, index).cost > remaining(turn, layout)
}

export function laneFull(turn: Turn, layout: Placement[], lane: number): boolean {
  const joining = layout.filter((placed) => placed.lane === lane).length
  return turn.lanes[lane - 1].count + joining >= turn.lanePlaces
}

export function refusal(turn: Turn, layout: Placement[], index: number, lane: number): Refusal | null {
  if (layout.length >= turn.mostCards) return "turn_full"
  if (laneFull(turn, layout, lane)) return "lane_full"
  return overBudget(turn, layout, index) ? "over_budget" : null
}

export function hasRoom(turn: Turn): boolean {
  return (
    turn.lanes.some((lane) => !laneFull(turn, [], lane.number)) &&
    turn.hand.some((card) => !overBudget(turn, [], card.index))
  )
}

export function dealt(turn: Turn, layout: Placement[], lane: number): { mine: number; theirs: number } {
  const { mine, theirs } = turn.lanes[lane - 1]
  const joining = layout.filter((placed) => placed.lane === lane).map((placed) => cardOf(turn, placed.index))
  const attack = joining.reduce((sum, card) => sum + card.attack, mine.attack)
  const defence = joining.reduce((sum, card) => sum + card.defence, mine.defence)
  return { mine: Math.max(0, attack - theirs.defence), theirs: Math.max(0, theirs.attack - defence) }
}

export function figure(turn: Turn, layout: Placement[], lane: number): number {
  const struck = dealt(turn, layout, lane)
  return struck.mine - struck.theirs
}

export function projectedLead(turn: Turn, layout: Placement[], lead: number): number {
  return turn.lanes.reduce((sum, lane) => sum + figure(turn, layout, lane.number), lead)
}

export function litSegments(lead: number): { lead: number; trail: number } {
  const clamp = (amount: number) => Math.min(SCORE_SEGMENTS, Math.max(0, amount))
  return { lead: clamp(lead), trail: clamp(-lead) }
}

export function signed(amount: number): string {
  if (amount === 0) return "0"
  return amount > 0 ? `+${amount}` : `−${Math.abs(amount)}`
}

export function fill(template: string, values: Record<string, string>): string {
  return template.replace(/%(\w+)%/g, (whole, key: string) => values[key] ?? whole)
}

export function pluralForm(count: number): "zero" | "one" | "other" {
  if (count === 0) return "zero"
  return count === 1 ? "one" : "other"
}

export type Draft = {
  turn: string
  layout: Placement[]
  selected: number | null
  sending: boolean
  failed: boolean
}

const drafts = new Map<string, Draft>()

export function draftFor(token: string, turn: string): Draft {
  const kept = drafts.get(token)
  if (kept?.turn === turn) return kept
  const fresh = { turn, layout: [], selected: null, sending: false, failed: false }
  drafts.set(token, fresh)
  return fresh
}

export const draftOf = (token: string): Draft | undefined => drafts.get(token)

export const forgetDraft = (token: string): void => void drafts.delete(token)

// What the notice says of a refused card; a full lane is already marked on the board.
export function refusalSentence(
  words: DOMStringMap,
  turn: Turn,
  layout: Placement[],
  refused: "turn_full" | "lane_full" | "over_budget",
): string {
  if (refused === "turn_full") return words.three!
  if (refused === "lane_full") return ""
  const left = remaining(turn, layout)
  const forms = { zero: words.overZero!, one: words.overOne!, other: words.overOther! }
  return fill(forms[pluralForm(left)], { n: String(left) })
}

export type SignWords = { plus: string; minus: string }

export function spokenSigned(amount: number, words: SignWords): string {
  if (amount === 0) return "0"
  return fill(amount > 0 ? words.plus : words.minus, { n: String(Math.abs(amount)) })
}
