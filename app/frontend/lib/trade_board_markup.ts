import type { Dataset } from "./booster_markup"
import type { Rarity } from "./card_types"
import { cloneFirstElement } from "./templates"
import type { Line, Side, TradeCard } from "./trade_board"

export type PriceRow = readonly [figure: string, label: string] | readonly []

export type DecksRow = readonly [names: string, dialog: string, removeLabel: string]

export type IndexedCard = TradeCard & {
  label: string
  tag: string
  available: string
  price: PriceRow | null
  decks: DecksRow | null
}

const number = (value: unknown): number => Number(value ?? 0) || 0

const text = (value: unknown): string => (typeof value === "string" ? value : "")

const texts = (value: unknown, size: number): string[] | null =>
  Array.isArray(value) && value.length === size ? value.map(text) : null

function priceFrom(value: unknown): PriceRow | null {
  if (!Array.isArray(value)) return null
  const pair = texts(value, 2)
  return pair ? [pair[0], pair[1]] : []
}

function decksFrom(value: unknown): DecksRow | null {
  const parts = texts(value, 3)
  return parts ? [parts[0], parts[1], parts[2]] : null
}

export function cardFrom(row: unknown): IndexedCard | null {
  if (!Array.isArray(row) || typeof row[0] !== "string" || row[0] === "") return null
  const [
    key,
    title,
    rarity,
    genre,
    goals,
    owned,
    reserved,
    max,
    copies,
    otherCopies,
    label,
    tag,
    available,
    price,
    decks,
  ] = row as unknown[]
  return {
    key: text(key),
    title: text(title),
    rarity: (text(rarity) || "common") as Rarity,
    genre: text(genre),
    goals: text(goals).split(" ").filter(Boolean),
    owned: number(owned),
    reserved: number(reserved),
    max: number(max),
    copies: number(copies),
    otherCopies: number(otherCopies),
    label: text(label),
    tag: text(tag),
    available: text(available),
    price: priceFrom(price),
    decks: decksFrom(decks),
  }
}

export function indexFrom(json: string | null | undefined): IndexedCard[] {
  let rows: unknown
  try {
    rows = JSON.parse(json || "[]")
  } catch {
    return []
  }
  return Array.isArray(rows) ? rows.flatMap((row) => cardFrom(row) ?? []) : []
}

export function lineFrom({ key, quantity }: Dataset): Line {
  return { key: key ?? "", quantity: number(quantity) }
}

export function priceNode(templates: readonly HTMLTemplateElement[], price: PriceRow | null): Element | null {
  if (!price) return null
  const template = templates.find((each) => each.dataset.sale === (price.length === 2 ? "priced" : "none"))
  const node = template ? cloneFirstElement(template) : null
  if (node && price.length === 2) {
    const [figure, label] = price
    const amount = node.querySelector(".picoin-amount")
    amount?.setAttribute("aria-label", label)
    const shown = amount?.querySelector(".picoin-amount__figure")
    if (shown) shown.textContent = figure
  }
  return node
}

function fill(item: Element, selector: string, value: string): void {
  const element = item.querySelector(selector)
  if (!element) return
  if (value === "") element.remove()
  else element.textContent = value
}

export function drawPick(
  template: HTMLTemplateElement,
  side: Side,
  card: IndexedCard,
  price: Node | null,
): HTMLLIElement | null {
  const item = cloneFirstElement<HTMLLIElement>(template)
  if (!item) return null
  item.dataset.side = side
  item.dataset.key = card.key
  item.querySelector(".trade-pick__card")?.classList.toggle("trade-pick__card--unavailable", card.max < 1)
  fill(item, ".trade-pick__owned", `×${card.owned}`)
  fill(item, ".trade-pick__reserved", card.tag)
  item.querySelector(".trade-pick__toggle")?.setAttribute("aria-label", card.label)
  const priceSlot = item.querySelector(".trade-pick__price")
  if (price) priceSlot?.replaceChildren(price)
  else priceSlot?.remove()
  fill(item, ".trade-pick__available", card.available)

  const holding = item.querySelector(".deck-holding")
  if (!card.decks) {
    holding?.remove()
  } else if (holding) {
    const [names, dialog, removeLabel] = card.decks
    fill(holding, ".deck-holding__names", names)
    const opener = holding.querySelector("[data-dialog-opener-dialog-value]")
    opener?.setAttribute("data-dialog-opener-dialog-value", dialog)
    opener?.setAttribute("aria-label", removeLabel)
  }
  return item
}
