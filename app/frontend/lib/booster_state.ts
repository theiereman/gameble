import { atZero, heldSkippingQueued, owedBankDue, phaseForBank, reserveCount, type ScreenMoment } from "./booster_bank"
import { handDone, storedAfterRebuild, topOfPile } from "./booster_rules"
import {
  REVEAL_GUARD,
  type BannerAsked,
  type BoosterBank,
  type BoosterStart,
  type BoosterState,
  type FocusTarget,
  type HeldCapsules,
} from "./booster_types"
import { NO_MARKS } from "./opening_timings"
import type { OpeningAnswer } from "./opening"
import { celebrationResults, restoredCelebration, type CelebrationResult } from "./celebration"

export function start({
  bank: serverBank,
  reserve,
  held: serverHeld,
  confirming,
  openedTokens,
  opened,
  layout,
  now,
  celebrationRemembered,
  preview,
}: BoosterStart): BoosterState {
  const alreadyOpened = openedTokens.map((token) => ({ token }))
  const { bank, held } = heldSkippingQueued({ bank: serverBank, held: serverHeld }, [...confirming, ...alreadyOpened])
  const sealed = reserveCount(bank, reserve) > 0
  const fresh: BoosterState = {
    bank,
    reserve,
    bankGeneration: 0,
    bankOwed: false,
    phase: sealed ? "sealed" : "empty",
    status: sealed ? "sealed" : "waiting",
    opening: false,
    pendingKey: null,
    held,
    confirming,
    answer: null,
    provisional: false,
    revealsOwed: [],
    revealDue: null,
    revealed: [],
    revealedAt: [],
    marks: NO_MARKS,
    revealing: [],
    legendary: null,
    legendaryRunning: false,
    revealingAll: false,
    revealAllUsed: false,
    storing: false,
    stored: [],
    counts: null,
    dealt: false,
    armed: false,
    headShown: false,
    canisterAway: false,
    docks: 0,
    reason: null,
    banner: null,
    bannerKey: 0,
    layout,
    pendingLayout: null,
    rebuilds: 0,
    zoom: null,
    celebrationPending: null,
    celebrationOwed: [],
    celebration: null,
    celebrationStill: false,
    celebrationAnnounced: false,
    celebrationSteps: 0,
    goalsPending: [],
    goalsReached: [],
    lockDepth: 0,
    focus: preview ? null : sealed ? "open" : "home",
    marketMoves: {},
  }
  if (!opened) return fresh
  const celebration = restoredCelebration(opened.setTiers, celebrationRemembered)
  return {
    ...shownHand(fresh, opened, now),
    celebration,
    celebrationStill: celebration !== null,
    celebrationAnnounced: celebration !== null,
  }
}

export function shownHand(state: BoosterState, answer: OpeningAnswer, now: number): BoosterState {
  const revealed = answer.cards.map(() => true)
  return {
    ...state,
    phase: "dealt",
    status: "complete",
    answer,
    revealed,
    revealedAt: answer.cards.map(() => now - REVEAL_GUARD),
    stored: storedAfterRebuild(revealed, [], state.layout),
    dealt: true,
    headShown: true,
    canisterAway: true,
  }
}

export function idle(state: BoosterState): boolean {
  return (
    !state.opening &&
    state.revealing.length === 0 &&
    !state.revealingAll &&
    !state.storing &&
    state.lockDepth === 0 &&
    state.phase !== "opening"
  )
}

const moment = (state: BoosterState): ScreenMoment => ({
  phase: state.phase,
  idle: idle(state),
  handPutAway: handDone(state),
})

export function lock(state: BoosterState): BoosterState {
  return { ...state, lockDepth: state.lockDepth + 1 }
}

export function unlock(state: BoosterState): BoosterState {
  return state.lockDepth === 0 ? state : { ...state, lockDepth: state.lockDepth - 1 }
}

export function lockReleased(state: BoosterState): BoosterState {
  return state.lockDepth === 0 ? state : { ...state, lockDepth: 0 }
}

export function locked(state: BoosterState): boolean {
  return state.lockDepth > 0
}

function cardToFocus(state: BoosterState): number | null {
  if (state.phase !== "dealt" || !state.answer) return null
  if (state.layout === "phone") return topOfPile(state.revealed, state.stored)
  const index = state.revealed.findIndex((shown) => !shown)
  return index === -1 ? null : index
}

export function focusTarget(state: BoosterState): FocusTarget | null {
  const { focus } = state
  if (focus === null) return null
  if (typeof focus === "object" || focus === "open" || focus === "home") return focus
  const index = cardToFocus(state)
  if (index !== null) return { card: index }
  return reserveCount(state.bank, state.reserve) > 0 ? "open" : "home"
}

export function focusGiven(state: BoosterState): BoosterState {
  return state.focus === null ? state : { ...state, focus: null }
}

export function bannerShown(state: BoosterState, banner: BannerAsked): BoosterState {
  if (state.layout === "phone") return state
  const key = state.bannerKey + 1
  return { ...state, bannerKey: key, banner: { key, ...banner } }
}

export function bannerEnded(state: BoosterState, key: number): BoosterState {
  return state.banner?.key === key ? { ...state, banner: null } : state
}

export function goalsAnnounced(state: BoosterState): BoosterState {
  return state.goalsPending.length === 0 ? state : { ...state, goalsPending: [], goalsReached: state.goalsPending }
}

export function celebrate(before: BoosterState): BoosterState {
  const state = goalsAnnounced(before)
  const owed = state.celebration === null && !state.provisional ? state.celebrationOwed : []
  if (state.celebrationPending === null && owed.length === 0) return state
  const results = celebrationResults([...owed, ...(state.celebrationPending ?? [])])
  const taken = { ...state, celebrationPending: null, celebrationOwed: owed.length > 0 ? [] : state.celebrationOwed }
  if (results.length === 0) return taken
  return {
    ...taken,
    celebration: results,
    celebrationStill: false,
    celebrationAnnounced: false,
    celebrationSteps: 0,
  }
}

export function shownCelebration(state: BoosterState): readonly CelebrationResult[] | null {
  return state.banner === null ? state.celebration : null
}

export function celebrationToAnnounce(state: BoosterState): readonly CelebrationResult[] | null {
  return state.celebrationAnnounced ? null : shownCelebration(state)
}

export function celebrationStepped(state: BoosterState): BoosterState {
  return state.celebration !== null && state.celebration.length > 1
    ? { ...state, celebrationSteps: state.celebrationSteps + 1 }
    : state
}

export function celebrationDismissed(state: BoosterState): BoosterState {
  return state.celebration === null ? state : { ...state, celebration: null, focus: "open" }
}

export function shownResult(state: BoosterState): number {
  const count = state.celebration?.length ?? 0
  return count > 0 ? state.celebrationSteps % count : 0
}

export function celebrationSpoken(state: BoosterState): BoosterState {
  return state.celebrationAnnounced ? state : { ...state, celebrationAnnounced: true }
}

export function completed(state: BoosterState): BoosterState {
  return celebrate({
    ...state,
    status: "complete",
    focus: reserveCount(state.bank, state.reserve) > 0 ? "open" : "home",
  })
}

export function bankChanged(state: BoosterState, bank: BoosterBank): BoosterState {
  return { ...state, bank, bankGeneration: state.bankGeneration + 1 }
}

export function bankFetched(
  state: BoosterState,
  serverBank: BoosterBank,
  generation: number,
  serverHeld: HeldCapsules | null = null,
): BoosterState {
  if (generation !== state.bankGeneration) return state
  const { bank, held } = serverHeld
    ? heldSkippingQueued({ bank: serverBank, held: serverHeld }, state.confirming)
    : { bank: serverBank, held: state.held }
  const changed = { ...bankChanged(state, bank), held }
  const phase = phaseForBank(state.phase, reserveCount(bank, state.reserve))
  if (phase === state.phase) return changed
  return { ...changed, phase, status: phase === "sealed" ? "sealed" : "waiting", reason: null }
}

export function countdownAtZero(state: BoosterState): "bank" | "owe" {
  return atZero(moment(state))
}

export function bankFetchOwed(state: BoosterState): BoosterState {
  return state.bankOwed ? state : { ...state, bankOwed: true }
}

export function bankDue(state: BoosterState): boolean {
  return state.bankOwed && owedBankDue(moment(state))
}

export function owedBankTaken(state: BoosterState): BoosterState {
  return state.bankOwed ? { ...state, bankOwed: false } : state
}
