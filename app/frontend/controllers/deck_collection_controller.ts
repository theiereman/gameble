import { Controller } from "@hotwired/stimulus"
import { SEARCH_PAUSE_MS } from "../lib/collection_filters"
import type { CollectionView, DeckStrings } from "../lib/deck_editor"
import { writeAttribute, writeFlag, writeText, writeValue } from "../lib/dom_writes"
import { columnsOf } from "../lib/grid_keys"
import { serverTemplate } from "../lib/server_html"
import { Debounce } from "../lib/set_search"

export type MoveIntent = { key: string; columns: number }

const sortOf = (option: HTMLAnchorElement): string => new URL(option.href).searchParams.get("sort") ?? ""

export default class DeckCollectionController extends Controller<HTMLElement> {
  static targets = ["entry", "form", "pick", "recommendations", "sort", "sortOption"]

  declare readonly entryTargets: HTMLElement[]
  declare readonly pickTargets: HTMLElement[]
  declare readonly hasFormTarget: boolean
  declare readonly formTarget: HTMLFormElement
  declare readonly hasSortTarget: boolean
  declare readonly sortTarget: HTMLInputElement
  declare readonly sortOptionTargets: HTMLAnchorElement[]
  declare readonly hasRecommendationsTarget: boolean
  declare readonly recommendationsTarget: HTMLElement

  private readonly typing = new Debounce(SEARCH_PAUSE_MS)

  disconnect(): void {
    this.typing.cancel()
  }

  render({ inDeck, active }: CollectionView, strings: DeckStrings): void {
    for (const entry of this.entryTargets) writeAttribute(entry, "tabindex", entry.dataset.ref === active ? "0" : "-1")
    for (const entry of [...this.entryTargets, ...this.pickTargets]) {
      const held = inDeck.has(entry.dataset.ref ?? "")
      writeAttribute(entry, "aria-pressed", String(held))
      writeAttribute(entry, "aria-label", `${entry.dataset.label ?? ""}${held ? strings.inDeckSuffix : ""}`)
      writeText(entry.querySelector(".deck-entry__action"), held ? strings.inDeck : strings.add)
    }
  }

  order(): string[] {
    return this.entryTargets.map((entry) => entry.dataset.ref ?? "")
  }

  focusActive(): void {
    this.entryTargets.find((entry) => entry.getAttribute("tabindex") === "0")?.focus()
  }

  aim(url: string): void {
    if (this.hasFormTarget) writeAttribute(this.formTarget, "action", url)
  }

  placeRecommendations(html: string): void {
    if (!this.hasRecommendationsTarget || this.recommendationsTarget.hasAttribute("data-narrowed")) return
    const fresh = serverTemplate(html).content.firstElementChild
    if (fresh) this.recommendationsTarget.replaceWith(fresh)
  }

  choose(event: Event): void {
    const ref = (event.currentTarget as HTMLElement).dataset.ref
    if (ref) this.dispatch("choose", { detail: { ref } })
  }

  search(event: Event): void {
    if ((event as InputEvent).isComposing) return
    this.typing.call(() => this.submit())
  }

  filter(): void {
    this.submit()
  }

  sort(event: Event): void {
    event.preventDefault()
    const option = event.currentTarget as HTMLAnchorElement
    const menu = option.closest("details")
    if (menu) {
      menu.open = false
      menu.querySelector("summary")?.focus()
    }
    this.sortBy(sortOf(option))
  }

  sortBy(sort: string): void {
    if (!this.hasSortTarget) return
    writeValue(this.sortTarget, sort)
    for (const option of this.sortOptionTargets) {
      const current = sortOf(option) === sort
      writeFlag(option, "aria-current", current)
      if (current) writeText(this.element.querySelector(".sort__current"), option.textContent ?? "")
    }
    this.submit()
  }

  keydown(event: KeyboardEvent): void {
    if (!(event.target instanceof HTMLElement) || !this.entryTargets.includes(event.target)) return
    const detail: MoveIntent = { key: event.key, columns: columnsOf(this.firstRowTops()) }
    const sent = this.dispatch("move", { detail })
    if (sent.defaultPrevented) event.preventDefault()
  }

  private submit(): void {
    this.typing.cancel()
    if (this.hasFormTarget) this.formTarget.requestSubmit()
  }

  private firstRowTops(): number[] {
    const tops: number[] = []
    for (const entry of this.entryTargets) {
      tops.push(entry.offsetTop)
      if (entry.offsetTop !== tops[0]) break
    }
    return tops
  }
}
