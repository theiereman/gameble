import { ALL_TRUMPS, BY_POPULARITY, sortRefs, visibleRefs, type Percentiles } from "./deck_collection_order"
import { coverageOfCards, coverageRulesOf, type CoverageRules } from "./deck_coverage"
import { coverageOf, type CoverageCell } from "./deck_editor_answers"
import { recommendedRefs } from "./deck_recommendations"
import { nextIndex } from "./grid_keys"
import { t, type Template, type Vars } from "./i18n"

export type { CoverageCell } from "./deck_editor_answers"

export const SLOT_COUNT = 12
export const PAGE_SIZE = 24

export type Availability = "available" | "unranked" | "reserved"

export type Entry = {
  ref: string
  game: string
  title: string
  label: string
  availability: Availability
  percentiles: Percentiles
  trump: string
  movesText: string
  movesSentence: string
}

export type Change =
  | { kind: "create"; name: string | null }
  | { kind: "rename"; name: string }
  | { kind: "add"; ref: string; slot: number }
  | { kind: "remove"; ref: string; slot: number }

export type Notice =
  | { kind: "added" | "removed"; ref: string; count: number }
  | { kind: "full" | "same_game" | "save_failed" }
  | { kind: "unavailable"; reason: Exclude<Availability, "available"> }
  | { kind: "refused"; message: string }
  | { kind: "sorted"; call: string }

export type DeckState = {
  token: string | null
  url: string | null
  name: string
  savedName: string
  slots: readonly (string | null)[]
  entries: Readonly<Record<string, Entry>>
  order: readonly string[]
  sort: string
  trump: string
  query: string
  shown: number
  coverage: readonly CoverageCell[] | null
  coverageRules: CoverageRules | null
  pending: readonly Change[]
  active: string | null
  notice: Notice | null
  noticeCount: number
  nameRefusal: string | null
}

export type Saved = {
  token?: string
  url?: string
  name?: string
  slot?: number
  count?: number
  slots?: unknown
}

export type DeckStrings = {
  add: string
  added: string
  countHidden: string
  deleteTitle: string
  full: string
  inDeck: string
  inDeckSuffix: string
  removeSlot: string
  removed: string
  sameGame: string
  saveFailed: string
  saveStateFailed: string
  saveStateSaved: string
  saveStateSaving: string
  notYetRanked: string
  noFreeCopy: string
  sorted: string
  calls: Readonly<Record<string, string>>
}

export type SlotView = { ref: string; label: string; moves: string } | null

export type CollectionView = {
  sort: string
  trump: string
  shown: readonly string[]
  ahead: readonly string[]
  matches: number
  recommended: readonly string[]
  inDeck: ReadonlySet<string>
  active: string | null
  entries: Readonly<Record<string, Entry>>
}

export type Request = { url: string; method: "POST" | "PATCH" | "DELETE"; body: Record<string, string | null> }

const NAME_CODES = ["deck_name_required", "deck_name_too_long", "deck_name_taken"]

type Start = {
  token: string | null
  url: string | null
  name: string
  slots: readonly (string | null)[]
  entries: readonly Entry[]
  slotted?: readonly Entry[]
  coverage?: unknown
  coverageRules?: unknown
}

const byRef = (entries: readonly Entry[]): Record<string, Entry> =>
  Object.fromEntries(entries.map((entry) => [entry.ref, entry]))

export function start({ token, url, name, slots, entries, slotted = [], coverage, coverageRules }: Start): DeckState {
  const filled = Array.from({ length: SLOT_COUNT }, (_, index) => slots[index] || null)
  return {
    token: token || null,
    url: url || null,
    name,
    savedName: name,
    slots: filled,
    entries: { ...byRef(slotted), ...byRef(entries) },
    order: entries.map((entry) => entry.ref),
    sort: BY_POPULARITY,
    trump: ALL_TRUMPS,
    query: "",
    shown: PAGE_SIZE,
    coverage: coverageOf(coverage),
    coverageRules: coverageRulesOf(coverageRules),
    pending: [],
    active: entries[0]?.ref ?? null,
    notice: null,
    noticeCount: 0,
    nameRefusal: null,
  }
}

export const countOf = (state: DeckState): number => state.slots.filter((ref) => ref !== null).length

export function deckCoverage(state: DeckState): readonly CoverageCell[] | null {
  if (!state.coverage || !state.coverageRules) return state.coverage
  const cards = state.slots.flatMap((ref) => {
    const entry = ref === null ? undefined : state.entries[ref]
    return entry ? [entry.percentiles] : []
  })
  return coverageOfCards(
    state.coverage.map((cell) => cell.call),
    cards,
    state.coverageRules,
  )
}

const sortedOrder = (state: DeckState): string[] => sortRefs(state.entries, state.order, state.sort)

const filteredOrder = (state: DeckState): string[] =>
  visibleRefs(state.entries, sortedOrder(state), state.trump, state.query)

const visibleOrder = (state: DeckState): string[] => filteredOrder(state).slice(0, state.shown)

function withActiveShown(state: DeckState): DeckState {
  const visible = visibleOrder(state)
  return state.active !== null && visible.includes(state.active) ? state : { ...state, active: visible[0] ?? null }
}

function noticed(state: DeckState, notice: Notice): DeckState {
  return { ...state, notice, noticeCount: state.noticeCount + 1 }
}

function queued(state: DeckState, change: Change): readonly Change[] {
  if (state.token !== null || state.pending.some((pending) => pending.kind === "create"))
    return [...state.pending, change]
  if (change.kind === "rename") return [...state.pending, { kind: "create", name: change.name }]
  return [...state.pending, { kind: "create", name: null }, change]
}

function withSlot(slots: readonly (string | null)[], slot: number, ref: string | null): (string | null)[] {
  return slots.map((current, index) => (index === slot - 1 ? ref : current))
}

function take(state: DeckState, slot: number): DeckState {
  const ref = state.slots[slot - 1]
  if (!ref) return state
  const slots = withSlot(state.slots, slot, null)
  const next = { ...state, slots, pending: queued(state, { kind: "remove", ref, slot }) }
  return noticed(next, { kind: "removed", ref, count: countOf(next) })
}

export function choose(state: DeckState, ref: string): DeckState {
  const entry = state.entries[ref]
  if (!entry) return state
  const active = visibleOrder(state).includes(ref) ? { ...state, active: ref } : state
  const slot = state.slots.indexOf(ref)
  if (slot !== -1) return take(active, slot + 1)
  if (entry.availability !== "available") return noticed(active, { kind: "unavailable", reason: entry.availability })
  if (state.slots.some((held) => held !== null && state.entries[held]?.game === entry.game))
    return noticed(active, { kind: "same_game" })
  const free = state.slots.indexOf(null)
  if (free === -1) return noticed(active, { kind: "full" })
  const next = { ...active, slots: withSlot(state.slots, free + 1, ref) }
  const added = { ...next, pending: queued(state, { kind: "add", ref, slot: free + 1 }) }
  return noticed(added, { kind: "added", ref, count: countOf(added) })
}

export function removeSlot(state: DeckState, slot: number): DeckState {
  return take(state, slot)
}

export function rename(state: DeckState, typed: string): DeckState {
  const name = typed.trim()
  if (name === state.name) return state.nameRefusal ? { ...state, nameRefusal: null } : state
  return { ...state, name, nameRefusal: null, pending: queued(state, { kind: "rename", name }) }
}

export function sortBy(state: DeckState, sort: string): DeckState {
  return sort === state.sort ? state : withActiveShown({ ...state, sort, shown: PAGE_SIZE })
}

export function chooseGap(state: DeckState, call: string): DeckState {
  return noticed(withActiveShown({ ...state, sort: call, shown: PAGE_SIZE }), { kind: "sorted", call })
}

export function filterBy(state: DeckState, trump: string): DeckState {
  if (trump === state.trump) return state
  return withActiveShown({ ...state, trump, shown: PAGE_SIZE })
}

export function searchFor(state: DeckState, typed: string): DeckState {
  const query = typed.trim()
  if (query === state.query) return state
  const next = { ...state, query, shown: PAGE_SIZE }
  const first = visibleOrder(next)[0] ?? null
  return { ...next, active: first }
}

export function showMore(state: DeckState): DeckState {
  return { ...state, shown: state.shown + PAGE_SIZE }
}

export function nextToSend(state: DeckState): Change | null {
  return state.pending[0] ?? null
}

export function requestFor(state: DeckState, change: Change, createUrl: string): Request | null {
  if (change.kind === "create") return { url: createUrl, method: "POST", body: { name: change.name } }
  if (state.url === null) return null
  if (change.kind === "rename") return { url: state.url, method: "PATCH", body: { name: change.name } }
  return { url: `${state.url}/cards`, method: change.kind === "add" ? "POST" : "DELETE", body: { ref: change.ref } }
}

const renamedLater = (pending: readonly Change[]): boolean =>
  pending.some((change) => change.kind === "rename" || change.kind === "create")

export function saved(state: DeckState, body: Saved): DeckState {
  const [head, ...rest] = state.pending
  if (!head) return state
  const next = { ...state, pending: rest }
  if (head.kind === "add") return { ...next, slots: placedAt(state.slots, head.ref, body.slot) }
  if (head.kind === "remove") return next
  const savedName = body.name ?? state.savedName
  const named = { ...next, savedName, name: renamedLater(rest) ? state.name : savedName }
  return head.kind === "create" ? { ...named, token: body.token ?? null, url: body.url ?? null } : named
}

function placedAt(slots: readonly (string | null)[], ref: string, slot: unknown): readonly (string | null)[] {
  const from = slots.indexOf(ref)
  if (typeof slot !== "number" || from === -1 || slot - 1 === from || slot < 1 || slot > SLOT_COUNT) return slots
  const swapped = [...slots]
  swapped[from] = slots[slot - 1] ?? null
  swapped[slot - 1] = ref
  return swapped
}

export function failed(state: DeckState): DeckState {
  return noticed(state, { kind: "save_failed" })
}

function reverted(slots: readonly (string | null)[], change: Change): readonly (string | null)[] {
  if (change.kind === "add") return slots.map((ref) => (ref === change.ref ? null : ref))
  if (change.kind === "remove" && slots[change.slot - 1] === null && !slots.includes(change.ref))
    return withSlot(slots, change.slot, change.ref)
  return slots
}

function refusedName(state: DeckState, rest: readonly Change[], message: string): DeckState {
  return { ...state, pending: rest, name: renamedLater(rest) ? state.name : state.savedName, nameRefusal: message }
}

export function refused(state: DeckState, code: string, message: string): DeckState {
  const [head, ...rest] = state.pending
  if (!head) return state
  const byName = NAME_CODES.includes(code)
  if (head.kind === "create") {
    if (byName) return refusedName(state, rest.length > 0 ? [{ kind: "create", name: null }, ...rest] : [], message)
    const slots = [...state.pending].reverse().reduce(reverted, state.slots)
    return noticed({ ...state, slots, pending: [], name: state.savedName }, { kind: "refused", message })
  }
  if (head.kind === "rename") {
    if (byName) return refusedName(state, rest, message)
    return noticed(
      { ...state, pending: rest, name: renamedLater(rest) ? state.name : state.savedName },
      { kind: "refused", message },
    )
  }
  return noticed({ ...state, pending: rest, slots: reverted(state.slots, head) }, { kind: "refused", message })
}

export function move(state: DeckState, key: string, columns: number): DeckState {
  const order = visibleOrder(state)
  const index = state.active === null ? -1 : order.indexOf(state.active)
  if (index === -1) return state
  const next = nextIndex(key, index, order.length, columns)
  if (next === null || next === index) return state
  return { ...state, active: order[next] ?? state.active }
}

export function activateFirst(state: DeckState): DeckState {
  const first = visibleOrder(state)[0] ?? null
  return first === state.active ? state : { ...state, active: first }
}

export function focusAfterRemoval(state: DeckState, slot: number): number | null {
  const next = state.slots.findIndex((ref, index) => index >= slot && ref !== null)
  return next === -1 ? null : next + 1
}

export function slotsView(state: DeckState, strings: DeckStrings): SlotView[] {
  return state.slots.map((ref) => {
    const entry = ref === null ? undefined : state.entries[ref]
    if (!entry) return null
    return {
      ref: entry.ref,
      label: [t(strings.removeSlot, { card: entry.title }), entry.movesSentence].filter(Boolean).join(". "),
      moves: entry.movesText,
    }
  })
}

export function collectionView(state: DeckState): CollectionView {
  const filtered = filteredOrder(state)
  return {
    sort: state.sort,
    trump: state.trump,
    shown: filtered.slice(0, state.shown),
    ahead: filtered.slice(state.shown, state.shown + PAGE_SIZE),
    matches: filtered.length,
    recommended: recommendedRefs(state),
    inDeck: new Set(state.slots.filter((ref): ref is string => ref !== null)),
    active: state.active,
    entries: state.entries,
  }
}

export function noticeText(state: DeckState, strings: DeckStrings): string {
  const notice = state.notice
  if (!notice) return ""
  const template: Template = {
    added: strings.added,
    removed: strings.removed,
    full: strings.full,
    same_game: strings.sameGame,
    save_failed: strings.saveFailed,
    unavailable: "reason" in notice && notice.reason === "unranked" ? strings.notYetRanked : strings.noFreeCopy,
    refused: "message" in notice ? notice.message : "",
    sorted: strings.sorted,
  }[notice.kind]
  const card = "ref" in notice ? (state.entries[notice.ref]?.title ?? "") : ""
  const call = "call" in notice ? (strings.calls[notice.call] ?? notice.call) : ""
  const vars: Vars = { card, call }
  if ("count" in notice) vars.count = notice.count
  return t(template, vars)
}
