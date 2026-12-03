import { Controller } from "@hotwired/stimulus"
import { csrfToken } from "../lib/booster_page"
import {
  SIZE,
  cardData,
  cardOf,
  entryLook,
  costAfter,
  costOf,
  placesOf,
  refusalFor,
  undoMove,
  type Card,
  type Places,
  type Undo,
} from "../lib/deck_editor"
import { DeckDrag } from "../lib/deck_drag"
import { clearMarks, markLanding } from "../lib/deck_place_marks"
import { DeckSheet, type Preview } from "../lib/deck_sheet"
import { landingOf, type Reference } from "../lib/deck_stats"
import { sendChange } from "../lib/deck_editor_save"
import {
  writeAttribute,
  writeData,
  writeDisabled,
  writeHidden,
  writeText,
  writeValue,
  writeWrappedButton,
} from "../lib/dom_writes"
import { columnsOf, nextIndex } from "../lib/grid_keys"
import { t, type Vars } from "../lib/i18n"
import "../lib/turbo"

type Strings = Record<string, string>

export default class extends Controller<HTMLElement> {
  static targets = [
    "place",
    "entry",
    "name",
    "refusal",
    "gameTag",
    "status",
    "undo",
    "moves",
    "unselect",
    "advance",
    "retreat",
    "deleteTitle",
  ]
  static values = {
    deckUrl: String,
    swapUrl: String,
    moveUrl: String,
    name: String,
    budget: Number,
    reference: Object,
    strings: Object,
  }

  declare readonly placeTargets: HTMLElement[]
  declare readonly entryTargets: HTMLElement[]
  declare readonly nameTarget: HTMLInputElement
  declare readonly refusalTarget: HTMLElement
  declare readonly gameTagTarget: HTMLElement
  declare readonly statusTarget: HTMLElement
  declare readonly undoTarget: HTMLElement
  declare readonly movesTarget: HTMLElement
  declare readonly unselectTarget: HTMLElement
  declare readonly advanceTarget: HTMLElement
  declare readonly retreatTarget: HTMLElement
  declare readonly hasDeleteTitleTarget: boolean
  declare readonly deleteTitleTarget: HTMLElement
  declare readonly deckUrlValue: string
  declare readonly swapUrlValue: string
  declare readonly moveUrlValue: string
  declare readonly nameValue: string
  declare readonly budgetValue: number
  declare readonly referenceValue: Reference
  declare readonly stringsValue: Strings

  private places: Places = []
  private readonly cards = new Map<string, Card>()
  private readonly faces = new Map<string, HTMLElement>()
  private selected: number | null = null
  private hovered: Card | null = null
  private sheet: DeckSheet | null = null
  private undoing: Undo | null = null
  private busy = false
  private message = ""
  private savedName = ""
  private drag = new DeckDrag(this.element, {
    targetAt: (x, y) => this.targetAt(x, y),
    lift: (button) => this.lift(button),
    over: (button, index) => this.over(button, index),
    drop: (button, index) => void this.drop(button, index),
    end: () => clearMarks(this.placeTargets),
  })

  connect(): void {
    this.savedName = this.nameValue
    this.placeTargets.forEach((place) => this.learn(this.button(place)))
    this.places = this.placeTargets.map((place) => this.known(this.button(place).dataset.ref))
    this.drag.connect()
    this.sheet = new DeckSheet(this.element, this.referenceValue, this.budgetValue, this.stringsValue)
    this.render()
  }

  disconnect(): void {
    this.drag.disconnect()
  }

  entryTargetConnected(button: HTMLElement): void {
    this.learn(button)
    this.restyleEntry(button)
    if (!this.entryTargets.some((entry) => entry.tabIndex === 0))
      this.rove(this.entryTargets.find((entry) => !entry.hidden))
  }

  press(event: PointerEvent): void {
    if (!this.busy) this.drag.press(event)
  }

  pick(event: Event): void {
    if (this.drag.consumeClick() || this.busy) return
    const button = event.currentTarget as HTMLElement
    const index = this.indexOf(button)
    if (index !== -1) return this.select(this.selected === index ? null : index)
    const landing = landingOf(this.places, this.selected)
    if (landing === null) return window.Turbo.visit(button.dataset.url ?? "")
    void this.swap(landing, cardOf(button))
  }

  hover(event: Event): void {
    this.hovered = cardOf(event.currentTarget as HTMLElement)
    this.render()
  }

  unhover(): void {
    this.hovered = null
    this.render()
  }

  clear(): void {
    if (this.selected !== null) this.select(null)
  }

  remove(): void {
    if (this.selected !== null && this.places[this.selected] && !this.busy) void this.swap(this.selected, null)
  }

  advance(): void {
    this.shift(-1)
  }

  retreat(): void {
    this.shift(1)
  }

  undo(): void {
    const undo = this.undoing
    if (!undo || this.busy) return
    const done = undo.kind === "swap" ? this.swap(undo.index, undo.card, false) : this.move(undo.from, undo.to, false)
    void done.then((saved) => {
      if (!saved) this.undoing = undo
      this.render()
    })
  }

  async rename(event: Event): Promise<void> {
    if (event instanceof KeyboardEvent) event.preventDefault()
    const name = this.nameTarget.value.trim()
    if (name === this.savedName) return
    const result = await sendChange({ url: this.deckUrlValue, method: "PATCH", body: { name }, csrfToken: csrfToken() })
    if (result.kind === "saved") {
      this.savedName = typeof result.body.name === "string" ? result.body.name : name
      writeValue(this.nameTarget, this.savedName)
      writeText(this.refusalTarget, "")
      if (this.hasDeleteTitleTarget)
        writeText(this.deleteTitleTarget, t(this.stringsValue.deleteTitle ?? "", { deck: this.savedName }))
      return
    }
    writeText(this.refusalTarget, result.kind === "refused" ? result.message : (this.stringsValue.saveFailed ?? ""))
    writeValue(this.nameTarget, this.savedName)
  }

  entryKey(event: KeyboardEvent): void {
    if (event.altKey || event.ctrlKey || event.metaKey || event.shiftKey) return
    const shown = this.entryTargets.filter((entry) => !entry.hidden)
    const index = shown.indexOf(event.currentTarget as HTMLElement)
    const columns = columnsOf(shown.map((entry) => entry.getBoundingClientRect().top))
    const next = index === -1 ? null : nextIndex(event.key, index, shown.length, columns)
    if (next === null) return
    event.preventDefault()
    const target = shown[next]
    this.rove(target)
    target?.focus()
  }

  rove(target: HTMLElement | undefined): void {
    const current = target instanceof HTMLElement ? target : undefined
    for (const entry of this.entryTargets) entry.tabIndex = entry === current ? 0 : -1
  }

  focusEntry(event: FocusEvent): void {
    this.rove(event.currentTarget as HTMLElement)
  }

  private button(place: HTMLElement): HTMLElement {
    return place.querySelector<HTMLElement>(".deck-place")!
  }

  private indexOf(button: HTMLElement): number {
    return this.placeTargets.findIndex((place) => place.contains(button))
  }

  private learn(button: HTMLElement): void {
    const ref = button.dataset.ref
    if (!ref) return
    this.cards.set(ref, cardOf(button))
    const face = button.querySelector<HTMLElement>(".deck-face")
    if (face) this.faces.set(ref, face)
  }

  private known(ref: string | undefined): Card | null {
    return ref ? (this.cards.get(ref) ?? null) : null
  }

  private select(index: number | null): void {
    this.selected = index
    this.render()
    this.restyleEntries()
  }

  private shift(step: number): void {
    const from = this.selected
    if (from === null || this.busy) return
    const to = from + step
    if (to >= 0 && to < SIZE) void this.move(from, to, true, true)
  }

  private async swap(index: number, card: Card | null, record = true): Promise<boolean> {
    const reason = card ? refusalFor(this.places, index, card, this.budgetValue) : null
    if (card && reason) {
      this.say(reason === "game_in_deck" ? "gameInDeck" : "tooExpensive")
      return false
    }
    const before = this.places[index] ?? null
    const answer = await this.save(this.swapUrlValue, { slot: index + 1, ref: card?.ref ?? "" })
    if (!answer) return false
    this.undoing = record ? { kind: "swap", index, card: before } : null
    this.selected = null
    const total = costOf(this.places)
    const vars: Vars = { card: card?.title ?? "", out: before?.title ?? "", position: index + 1, total }
    this.say(!card ? "emptied" : before ? "swapped" : "filled", vars, record ? "" : "undone")
    return true
  }

  private async move(from: number, to: number, record = true, keepSelected = false): Promise<boolean> {
    const card = this.places[from]
    const answer = await this.save(this.moveUrlValue, { from: from + 1, to: to + 1 })
    if (!answer || !card) return false
    this.undoing = record ? undoMove(from, to) : null
    this.selected = keepSelected ? to : null
    this.say("moved", { card: card.title, position: to + 1 }, record ? "" : "undone")
    if (keepSelected) this.button(this.placeTargets[to]!).focus()
    return true
  }

  private async save(url: string, body: Record<string, string | number>): Promise<boolean> {
    this.busy = true
    const result = await sendChange({ url, method: "PATCH", body, csrfToken: csrfToken() })
    this.busy = false
    if (result.kind !== "saved") {
      this.message = result.kind === "refused" ? result.message : (this.stringsValue.saveFailed ?? "")
      this.render()
      if (result.kind === "refused") window.Turbo.visit(window.location.href, { action: "replace" })
      return false
    }
    const refs = Array.isArray(result.body.places) ? (result.body.places as (string | null)[]) : []
    const places = placesOf(refs, this.cards)
    if (!places || places.length !== SIZE) {
      window.Turbo.visit(window.location.href, { action: "replace" })
      return false
    }
    this.places = places
    writeHidden(this.gameTagTarget, true)
    return true
  }

  private say(key: string, vars: Vars = {}, prefix = ""): void {
    const text = t(this.stringsValue[key] ?? "", vars)
    this.message = prefix ? `${this.stringsValue[prefix]} ${text}` : text
    this.render()
    this.restyleEntries()
  }

  private render(): void {
    this.placeTargets.forEach((place, index) => this.renderPlace(place, index))
    this.sheet?.show(this.places, this.preview())
    writeText(this.statusTarget, this.message)
    writeDisabled(this.undoTarget.querySelector("button"), this.undoing === null)
    const selected = this.selected
    writeHidden(this.unselectTarget, selected === null)
    writeHidden(this.movesTarget, selected === null || !this.places[selected])
    if (selected !== null) this.renderMoves(selected)
  }

  private preview(): Preview | null {
    const card = this.hovered
    const index = landingOf(this.places, this.selected)
    if (!card || index === null || refusalFor(this.places, index, card, Infinity)) return null
    return { index, card }
  }

  private renderMoves(selected: number): void {
    const card = this.places[selected]?.title ?? ""
    writeWrappedButton(this.advanceTarget, selected === 0, t(this.stringsValue.advanceNamed ?? "", { card }))
    writeWrappedButton(this.retreatTarget, selected === SIZE - 1, t(this.stringsValue.retreatNamed ?? "", { card }))
  }

  private renderPlace(place: HTMLElement, index: number): void {
    const button = this.button(place)
    const card = this.places[index] ?? null
    const slot = button.querySelector<HTMLElement>(".deck-place__face")!
    if ((button.dataset.ref ?? "") !== (card?.ref ?? "")) {
      slot.replaceChildren(...(card && this.faces.has(card.ref) ? [this.faces.get(card.ref)!.cloneNode(true)] : []))
      Object.assign(button.dataset, cardData(card))
    }
    const label = card ? this.stringsValue.placeFilled : this.stringsValue.placeEmpty
    writeAttribute(button, "aria-label", t(label ?? "", { card: card?.title ?? "", position: index + 1 }))
    writeAttribute(button, "aria-pressed", String(this.selected === index))
  }

  private restyleEntries(): void {
    this.entryTargets.forEach((entry) => this.restyleEntry(entry))
  }

  private restyleEntry(button: HTMLElement): void {
    const strings = this.stringsValue
    const card = cardOf(button)
    const { landing, target, refusal, over } = entryLook(this.places, this.selected, card, this.budgetValue)
    const entry = button.closest("li")!
    writeData(entry, "refusal", refusal)
    const stamp =
      refusal === "too_expensive"
        ? t(strings.tooExpensiveBy ?? "", { over })
        : refusal
          ? (strings.gameInDeck ?? "")
          : ""
    writeText(entry.querySelector(".deck-entry__stamp"), stamp)
    const label =
      landing === null
        ? t(strings.entry ?? "", { card: card.title, season: button.dataset.season ?? "", cost: card.cost })
        : t((target ? strings.replace : strings.fill) ?? "", {
            card: card.title,
            out: target?.title ?? "",
            position: landing + 1,
            total: costAfter(this.places, landing, card),
          })
    writeAttribute(button, "aria-label", label)
  }

  private targetAt(x: number, y: number): number | null {
    const place = document.elementFromPoint(x, y)?.closest<HTMLElement>("[data-deck-editor-target~=place]")
    const index = place ? this.placeTargets.indexOf(place) : -1
    return index === -1 ? null : index
  }

  private lift(button: HTMLElement): HTMLElement | null {
    const face = button.querySelector<HTMLElement>(".deck-face")
    if (!face) return null
    const from = this.indexOf(button)
    if (from !== -1) {
      this.placeTargets[from]!.dataset.dragging = ""
      return face
    }
    markLanding(this.placeTargets, this.places, cardOf(button), this.budgetValue, this.stringsValue)
    return face
  }

  private over(button: HTMLElement, index: number | null): void {
    this.placeTargets.forEach((place, at) => {
      if (at === index)
        place.dataset.drop = this.indexOf(button) !== -1 && index > this.indexOf(button) ? "after" : "before"
      else delete place.dataset.drop
    })
  }

  private async drop(button: HTMLElement, index: number | null): Promise<void> {
    if (index === null) return
    const from = this.indexOf(button)
    if (from === -1) await this.swap(index, cardOf(button))
    else if (from !== index) await this.move(from, index)
  }
}
