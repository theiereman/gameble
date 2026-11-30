import { Controller } from "@hotwired/stimulus"
import { PAGE_SIZE, type CollectionView, type DeckStrings, type Entry } from "../lib/deck_editor"
import { writeAttribute, writeChecked, writeFlag, writeHidden, writeText } from "../lib/dom_writes"
import { columnsOf } from "../lib/grid_keys"
import { NEAR_END_MARGIN } from "../lib/next_page"
import { serverTemplate } from "../lib/server_html"
import { cloneFirstElement } from "../lib/templates"

export type MoveIntent = { key: string; columns: number }

type Role = "entry" | "pick"

const FACES_PER_REQUEST = PAGE_SIZE * 2

const sortOf = (option: HTMLAnchorElement): string => new URL(option.href).searchParams.get("sort") ?? ""

export default class DeckCollectionController extends Controller<HTMLElement> {
  static targets = [
    "empty",
    "entry",
    "entryTemplate",
    "list",
    "more",
    "total",
    "pick",
    "recommendations",
    "recommended",
    "sortOption",
    "trump",
  ]
  static values = { facesUrl: String }

  declare readonly entryTargets: HTMLElement[]
  declare readonly hasEntryTemplateTarget: boolean
  declare readonly entryTemplateTarget: HTMLTemplateElement
  declare readonly hasListTarget: boolean
  declare readonly listTarget: HTMLElement
  declare readonly sortOptionTargets: HTMLAnchorElement[]
  declare readonly trumpTargets: HTMLInputElement[]
  declare readonly hasEmptyTarget: boolean
  declare readonly emptyTarget: HTMLElement
  declare readonly pickTargets: HTMLElement[]
  declare readonly hasRecommendedTarget: boolean
  declare readonly recommendedTarget: HTMLElement
  declare readonly hasRecommendationsTarget: boolean
  declare readonly recommendationsTarget: HTMLElement
  declare readonly hasMoreTarget: boolean
  declare readonly moreTarget: HTMLElement
  declare readonly hasTotalTarget: boolean
  declare readonly totalTarget: HTMLElement
  declare readonly facesUrlValue: string

  private readonly faces = new Map<string, HTMLTemplateElement>()
  private readonly requestedFaces = new Set<string>()
  private readonly unansweredFaces = new Set<string>()
  private ahead: readonly string[] = []
  private shownCount = 0
  private lastShown: Element | null = null
  private nearEnd?: IntersectionObserver
  private atEnd?: IntersectionObserver

  disconnect(): void {
    this.nearEnd?.disconnect()
    this.atEnd?.disconnect()
    this.nearEnd = undefined
    this.atEnd = undefined
    this.lastShown = null
    this.shownCount = 0
  }

  render(view: CollectionView, strings: DeckStrings): void {
    const shownItems = this.reorder(view)
    this.showRecommended(view)
    const shown = new Set(view.shown)
    for (const entry of this.entryTargets) {
      const ref = entry.dataset.ref ?? ""
      writeHidden(entry.closest("li"), !shown.has(ref))
      writeAttribute(entry, "tabindex", ref === view.active ? "0" : "-1")
    }
    for (const entry of [...this.entryTargets, ...this.pickTargets]) {
      const ref = entry.dataset.ref ?? ""
      const inDeck = view.inDeck.has(ref)
      writeAttribute(entry, "aria-pressed", String(inDeck))
      writeAttribute(entry, "aria-label", `${view.entries[ref]?.label ?? ""}${inDeck ? strings.inDeckSuffix : ""}`)
      writeText(entry.querySelector(".deck-entry__action"), inDeck ? strings.inDeck : strings.add)
    }
    for (const option of this.sortOptionTargets) {
      const current = sortOf(option) === view.sort
      writeFlag(option, "aria-current", current)
      if (current) writeText(this.element.querySelector(".sort__current"), option.textContent ?? "")
    }
    if (this.hasEmptyTarget) writeHidden(this.emptyTarget, view.matches > 0)
    if (this.hasTotalTarget) writeText(this.totalTarget, String(view.matches))
    if (this.hasMoreTarget) writeHidden(this.moreTarget, view.ahead.length === 0)
    for (const radio of this.trumpTargets) writeChecked(radio, radio.value === view.trump)
    this.ahead = view.ahead
    this.watchTheEnd(shownItems.at(-1) ?? null, view.shown.length)
    const faceless = this.facelessShown()
    for (const ref of this.unansweredFaces) if (!faceless.includes(ref)) this.unansweredFaces.delete(ref)
    this.askFaces(faceless)
  }

  focusActive(): void {
    this.entryTargets.find((entry) => entry.getAttribute("tabindex") === "0")?.focus()
  }

  choose(event: Event): void {
    const ref = (event.currentTarget as HTMLElement).dataset.ref
    if (ref) this.dispatch("choose", { detail: { ref } })
  }

  search(event: Event): void {
    this.dispatch("search", { detail: { query: (event.currentTarget as HTMLInputElement).value } })
  }

  more(event: Event): void {
    if (event.target instanceof Element && event.target.closest("button")) this.dispatch("more")
  }

  sort(event: Event): void {
    event.preventDefault()
    const option = event.currentTarget as HTMLAnchorElement
    const menu = option.closest("details")
    if (menu) {
      menu.open = false
      menu.querySelector("summary")?.focus()
    }
    this.dispatch("sort", { detail: { sort: sortOf(option) } })
  }

  filter(event: Event): void {
    const radio = event.currentTarget as HTMLInputElement
    if (radio.checked) this.dispatch("filter", { detail: { trump: radio.value } })
  }

  keydown(event: KeyboardEvent): void {
    if (!(event.target instanceof HTMLElement) || !this.entryTargets.includes(event.target)) return
    const detail: MoveIntent = { key: event.key, columns: columnsOf(this.firstRowTops()) }
    const sent = this.dispatch("move", { detail })
    if (sent.defaultPrevented) event.preventDefault()
  }

  private drawn(entry: Entry | undefined, role: Role): HTMLLIElement | null {
    if (!entry || !this.hasEntryTemplateTarget) return null
    const item = cloneFirstElement<HTMLLIElement>(this.entryTemplateTarget)
    const button = item?.querySelector<HTMLElement>(".deck-entry__toggle")
    if (!item || !button) return null
    button.dataset.ref = entry.ref
    button.dataset.deckCollectionTarget = role
    if (role === "pick") writeAttribute(button, "tabindex", "0")
    writeFlag(button, "aria-disabled", entry.availability !== "available")
    writeHidden(item.querySelector(".deck-entry__reserved"), entry.availability !== "reserved")
    writeHidden(item.querySelector(".deck-entry__action"), entry.availability !== "available")
    this.putFace(button)
    return item
  }

  private reorder({ shown, entries }: CollectionView): HTMLLIElement[] {
    if (!this.hasListTarget) return []
    const items = new Map(this.entryTargets.map((entry) => [entry.dataset.ref ?? "", entry.closest("li")]))
    const wanted = shown.flatMap((ref) => {
      const item = items.get(ref) ?? this.drawn(entries[ref], "entry")
      return item ? [item] : []
    })
    const current = Array.from(this.listTarget.children)
    if (!wanted.every((item, index) => current[index] === item)) this.listTarget.prepend(...wanted)
    return wanted
  }

  private showRecommended({ recommended, entries }: CollectionView): void {
    if (!this.hasRecommendedTarget) return
    if (this.hasRecommendationsTarget) writeHidden(this.recommendationsTarget, recommended.length === 0)
    const shown = this.pickTargets.map((pick) => pick.dataset.ref ?? "")
    if (shown.join() === recommended.join()) return
    const kept = new Map(this.pickTargets.map((pick) => [pick.dataset.ref ?? "", pick.closest("li")]))
    const items = recommended.flatMap((ref) => {
      const item = kept.get(ref) ?? this.drawn(entries[ref], "pick")
      return item ? [item] : []
    })
    this.recommendedTarget.replaceChildren(...items)
  }

  private watchTheEnd(last: Element | null, shownCount: number): void {
    this.nearEnd ??= new IntersectionObserver(
      (entries) => {
        if (entries.some((entry) => entry.isIntersecting)) this.askFaces(this.ahead)
      },
      { rootMargin: NEAR_END_MARGIN },
    )
    if (last !== this.lastShown) {
      if (this.lastShown) this.nearEnd.unobserve(this.lastShown)
      if (last) this.nearEnd.observe(last)
      this.lastShown = last
    }
    if (!this.hasMoreTarget || shownCount === this.shownCount) return
    this.shownCount = shownCount
    this.atEnd ??= new IntersectionObserver((entries) => {
      if (entries.some((entry) => entry.isIntersecting)) this.dispatch("more")
    })
    this.atEnd.unobserve(this.moreTarget)
    this.atEnd.observe(this.moreTarget)
  }

  private facelessShown(): string[] {
    return [...this.entryTargets, ...this.pickTargets]
      .filter((entry) => !entry.closest("li")?.hidden && entry.querySelector(".deck-entry__blank"))
      .map((entry) => entry.dataset.ref ?? "")
  }

  private askFaces(refs: readonly string[]): void {
    if (!this.facesUrlValue) return
    const missing = [...new Set(refs)].filter(
      (ref) => ref && !this.faces.has(ref) && !this.requestedFaces.has(ref) && !this.unansweredFaces.has(ref),
    )
    for (let from = 0; from < missing.length; from += FACES_PER_REQUEST)
      this.fetchFaces(missing.slice(from, from + FACES_PER_REQUEST))
  }

  private fetchFaces(refs: readonly string[]): void {
    for (const ref of refs) this.requestedFaces.add(ref)
    const query = new URLSearchParams(refs.map((ref) => ["refs[]", ref]))
    void fetch(`${this.facesUrlValue}?${query}`, { headers: { Accept: "text/html" } })
      .then((response) => (response.ok ? response.text() : ""))
      .catch(() => "")
      .then((html) => this.placeFaces(html, refs))
  }

  private placeFaces(html: string, asked: readonly string[]): void {
    for (const face of serverTemplate(html).content.querySelectorAll("template"))
      this.faces.set(face.dataset.ref ?? "", face)
    for (const ref of asked) {
      this.requestedFaces.delete(ref)
      if (!this.faces.has(ref)) this.unansweredFaces.add(ref)
    }
    for (const entry of [...this.entryTargets, ...this.pickTargets]) this.putFace(entry)
  }

  private putFace(entry: HTMLElement): void {
    const blank = entry.querySelector(".deck-entry__blank")
    const face = blank ? this.faceOf(entry.dataset.ref ?? "") : null
    if (blank && face) blank.replaceWith(face)
  }

  private faceOf(ref: string): Node | null {
    const fetched = this.faces.get(ref)
    if (fetched) return fetched.content.cloneNode(true)
    const drawn = [...this.entryTargets, ...this.pickTargets]
      .find((entry) => entry.dataset.ref === ref && entry.querySelector(".deck-card"))
      ?.querySelector(".deck-card")
    return drawn?.cloneNode(true) ?? null
  }

  private firstRowTops(): number[] {
    const tops: number[] = []
    for (const entry of this.entryTargets) {
      if (entry.closest("li")?.hidden) continue
      tops.push(entry.offsetTop)
      if (entry.offsetTop !== tops[0]) break
    }
    return tops
  }
}
