import type { Rarity } from "./card_types"
import type { CelebrationResult } from "./celebration"
import type { HeldCapsule, OpeningAnswer, OpeningResult, OpeningSetTier } from "./opening"
import type { OpeningMarks, OpeningTimings } from "./opening_timings"
import type { QueuedOpening } from "./opening_queue"

export type BoosterPhase = "sealed" | "empty" | "opening" | "dealt"

export type BoosterStatus = "sealed" | "arming" | "ejecting" | "inventory" | "legendarySignal" | "complete" | "waiting"

export type Reserve = "standard" | "special"

export type HeldCapsules = Readonly<Record<Reserve, HeldCapsule | null>>

export const NO_HELD: HeldCapsules = { standard: null, special: null }

export type MarketPlace = "entrust" | "sell"

export type MarketMove = Readonly<{ place: MarketPlace; amount: number; sent: boolean }>

export type BoosterBank = {
  available: number
  special: number
  openable: number
  reserveFull: boolean
  nextSpecialKind: string | null
  nextAvailableAt: string | null
  serverTime: string
  nextPackSize: number | null
  nextSpecialSize: number | null
}

export const REVEAL_GUARD = 400

export const CLICK_AFTER_DRAG = 300

export type Layout = "phone" | "narrow" | "wide"

export const PHONE_QUERY = "(max-width: 719px)"

export const NARROW_QUERY = "(max-width: 899px)"

export type RevealAllStep = { index: number; wait: "full" | "gap" }

export type RevealMode = "all" | "one_by_one"

export type OwedReveal = Readonly<{ token: string; url: string; mode: RevealMode; timings: OpeningTimings }>

export type OpeningOutcome = { kind: "opened" } | { kind: "refused"; code: string } | { kind: "failed" }

export type TierCounts = Record<Rarity, number>

export type Focus = "open" | "home" | "card" | { card: number } | { slot: number }

export type FocusTarget = "open" | "home" | { card: number } | { slot: number }

export type Banner = { key: number; tier: Rarity; large: boolean; line: string | null; reduced: boolean }

export type BannerAsked = Omit<Banner, "key">

export type BoosterState = Readonly<{
  bank: BoosterBank
  reserve: Reserve
  bankGeneration: number
  bankOwed: boolean
  phase: BoosterPhase
  status: BoosterStatus
  opening: boolean
  pendingKey: string | null
  held: HeldCapsules
  confirming: readonly QueuedOpening[]
  answer: OpeningAnswer | null
  provisional: boolean
  revealsOwed: readonly OwedReveal[]
  revealDue: OwedReveal | null
  revealed: readonly boolean[]
  revealedAt: readonly (number | undefined)[]
  marks: OpeningMarks
  revealing: readonly number[]
  legendary: number | null
  legendaryRunning: boolean
  revealingAll: boolean
  revealAllUsed: boolean
  storing: boolean
  stored: readonly boolean[]
  counts: TierCounts | null
  dealt: boolean
  armed: boolean
  headShown: boolean
  canisterAway: boolean
  docks: number
  reason: string | null
  banner: Banner | null
  bannerKey: number
  layout: Layout
  pendingLayout: Layout | null
  rebuilds: number
  zoom: number | null
  celebrationPending: readonly OpeningSetTier[] | null
  celebrationOwed: readonly OpeningSetTier[]
  celebration: readonly CelebrationResult[] | null
  celebrationStill: boolean
  celebrationAnnounced: boolean
  celebrationSteps: number
  goalsPending: readonly string[]
  goalsReached: readonly string[]
  lockDepth: number
  focus: Focus | null
  marketMoves: Readonly<Record<string, MarketMove>>
}>

export type BoosterStart = {
  bank: BoosterBank
  reserve: Reserve
  held: HeldCapsules
  confirming: readonly QueuedOpening[]
  openedTokens: readonly string[]
  opened: OpeningAnswer | null
  layout: Layout
  now: number
  celebrationRemembered: boolean
  preview: boolean
}

export type OpeningRefusal = Exclude<OpeningResult, { kind: "opened" }>

export type Activation = "reveal" | "store" | "zoom" | "none"

export type OpenVariant = "open" | "next" | "empty" | "skip"

export type Controls = Readonly<{
  open: OpenVariant
  openDisabled: boolean
  busy: boolean
  revealAllDisabled: boolean
  storedCount: number
  top: number | null
  plate: number | null
  zoomPrevious: boolean
  zoomNext: boolean
}>
