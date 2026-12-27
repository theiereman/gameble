import { amountDigits, groupDigits } from "./amount"
import type { Rarity } from "./card_types"

export type Layout = "wide" | "phone"
export type Field = "start"
export type RefusalCode = "invalidPrice" | "belowMinimum"

export type Edition = {
  ref: string
  title: string
  rarity: Rarity
  rarityName: string
  season: number
  free: number
  minimum: number
  stamp: number
  start: number | null
}

export type Refusal = { field: Field; code: RefusalCode }

// What the server worked out for the typed start: the commission, the amount received, the price the auction opens at and the orders left under it.
export type Figures = {
  commission: number | null
  received: number | null
  opening: number | null
  left: readonly number[]
}

export type ListingState = {
  editions: Readonly<Record<string, Edition>>
  loaded: readonly string[]
  figures: Figures | null
  chosen: string | null
  start: string
  duration: string
  layout: Layout
  sheetOpen: boolean
  shown: Refusal | null
}

export type Lines = {
  stamp: number
  commission: number | null
  received: number | null
}

export type Opening = { price: number | null; left: readonly number[] }

export type Typed = Readonly<{ start: string; duration: string }>

function byRef(editions: readonly Edition[]): Record<string, Edition> {
  return Object.fromEntries(editions.map((edition) => [edition.ref, edition]))
}

// The cells loaded in the grid are `loaded`; `editions` also keeps the chosen one when no loaded page holds its cell.
export function start(
  editions: readonly Edition[],
  typed: Typed,
  chosen: string | null,
  layout: Layout,
  loaded: readonly string[] = editions.map((edition) => edition.ref),
  figures: Figures | null = null,
): ListingState {
  const byRefs = byRef(editions)
  const known = chosen !== null && chosen in byRefs ? chosen : null
  return {
    editions: byRefs,
    loaded,
    figures,
    chosen: known,
    ...typed,
    layout,
    sheetOpen: false,
    shown: null,
  }
}

export function amountOf(text: string): bigint | null {
  const digits = amountDigits(text)
  return digits === null ? null : BigInt(digits)
}

export function chosenEdition(state: ListingState): Edition | null {
  return state.chosen === null ? null : (state.editions[state.chosen] ?? null)
}

// The grid's cells as they stand after a page loaded or the filters reloaded it; the chosen edition stays chosen.
export function know(state: ListingState, editions: readonly Edition[], loaded: readonly string[]): ListingState {
  return { ...state, editions: { ...state.editions, ...byRef(editions) }, loaded }
}

// The start the seller has not typed: empty, or the lowest order's price the chosen edition prefilled.
function untouched(state: ListingState): boolean {
  const prefilled = chosenEdition(state)?.start ?? null
  const typed = amountOf(state.start)
  return state.start.trim() === "" || (prefilled !== null && typed === BigInt(prefilled))
}

// Choosing an edition whose orders exist starts the auction at the start the server prefilled for it.
export function choose(state: ListingState, ref: string, locale = "en"): ListingState {
  if (!(ref in state.editions)) return state
  const prefilled = state.editions[ref].start
  const start = untouched(state) ? (prefilled === null ? "" : groupDigits(String(prefilled), locale)) : state.start
  const figures = ref === state.chosen ? state.figures : null
  return { ...state, chosen: ref, sheetOpen: state.layout === "phone", shown: null, start, figures }
}

export function figured(state: ListingState, figures: Figures): ListingState {
  return { ...state, figures }
}

// Only a phone holds the price and the duration in a sheet, and only for a chosen edition.
export function sheetShown(state: ListingState, shown: boolean): ListingState {
  const sheetOpen = shown && state.layout === "phone" && state.chosen !== null
  return state.sheetOpen === sheetOpen ? state : { ...state, sheetOpen }
}

export function setStart(state: ListingState, start: string): ListingState {
  return { ...state, start, shown: null }
}

export function setDuration(state: ListingState, duration: string): ListingState {
  return state.duration === duration ? state : { ...state, duration }
}

export function layoutAsked(state: ListingState, layout: Layout): ListingState {
  return state.layout === layout ? state : { ...state, layout, sheetOpen: false }
}

function positive(price: bigint | null): price is bigint {
  return price !== null && price > 0n
}

export function refusal(state: ListingState): Refusal | null {
  const edition = chosenEdition(state)
  if (!edition) return null
  const price = amountOf(state.start)
  if (!positive(price)) return { field: "start", code: "invalidPrice" }
  if (price < BigInt(edition.minimum)) return { field: "start", code: "belowMinimum" }
  return null
}

// What the typed start does with the chosen edition's orders: the price the auction opens at, and the orders under the start that stay open.
export function opening(state: ListingState): Opening | null {
  const figures = state.figures
  if (!chosenEdition(state) || !positive(amountOf(state.start)) || !figures) return null
  if (figures.opening === null && figures.left.length === 0) return null
  return { price: figures.opening, left: figures.left }
}

export function validate(state: ListingState): ListingState {
  return { ...state, shown: refusal(state) }
}

export function lines(state: ListingState): Lines | null {
  const edition = chosenEdition(state)
  if (!edition) return null
  const typed = positive(amountOf(state.start)) ? state.figures : null
  return { stamp: edition.stamp, commission: typed?.commission ?? null, received: typed?.received ?? null }
}
