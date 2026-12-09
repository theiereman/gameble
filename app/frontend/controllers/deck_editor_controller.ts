import { Controller } from "@hotwired/stimulus"
import { writeDock, writeMoves, type Chosen } from "../lib/deck_dock"
import {
  addRefusal,
  cardData,
  cardOf,
  costOf,
  entryLook,
  inserted,
  moved,
  placesOf,
  removed,
  type Card,
  type Formation,
} from "../lib/deck_editor"
import { DeckSheet, type Preview } from "../lib/deck_sheet"
import { DeckSortable } from "../lib/deck_sortable"
import { type Reference } from "../lib/deck_stats"
import {
  writeAttribute,
  writeData,
  writeDisabled,
  writeFlag,
  writeHidden,
  writeText,
  writeValue,
} from "../lib/dom_writes"
import { columnsOf, nextIndex } from "../lib/grid_keys"
import { t, type Vars } from "../lib/i18n"
import { LeaveGuard } from "../lib/leave_guard"

type Strings = Record<string, string>

// The chosen card: a place of the line-up by its number from 0, or a card of the collection.
type Selection = { place: number } | { entry: HTMLElement } | null

export default class extends Controller<HTMLElement> {
  static targets = [
    "place",
    "entry",
    "queue",
    "collectionList",
    "name",
    "title",
    "placeField",
    "save",
    "over",
    "status",
    "deleteTitle",
    "placeActions",
    "entryActions",
    "dock",
  ]
  static values = { budget: Number, reference: Object, strings: Object, unsaved: Boolean }

  declare readonly placeTargets: HTMLElement[]
  declare readonly entryTargets: HTMLElement[]
  declare readonly queueTarget: HTMLElement
  declare readonly nameTarget: HTMLInputElement
  declare readonly titleTarget: HTMLElement
  declare readonly placeFieldTargets: HTMLInputElement[]
  declare readonly saveTarget: HTMLElement
  declare readonly overTarget: HTMLElement
  declare readonly statusTarget: HTMLElement
  declare readonly hasDeleteTitleTarget: boolean
  declare readonly deleteTitleTarget: HTMLElement
  declare readonly placeActionsTarget: HTMLTemplateElement
  declare readonly entryActionsTarget: HTMLTemplateElement
  declare readonly dockTarget: HTMLElement
  declare readonly budgetValue: number
  declare readonly referenceValue: Reference
  declare readonly stringsValue: Strings
  declare readonly unsavedValue: boolean

  private formation: Formation = []
  private loaded = ""
  private readonly guard = new LeaveGuard(
    () => this.unsavedValue || this.draft() !== this.loaded,
    () => this.stringsValue.leaveUnsaved ?? "",
  )
  private selection: Selection = null
  private actionsHost: HTMLElement | null = null
  private hovered: Card | null = null
  private sheet: DeckSheet | null = null
  private message = ""
  private readonly faces = new Map<string, HTMLElement>()
  private readonly sortable = new DeckSortable(this.element, {
    lifted: () => this.select(null),
    accepts: (item) => this.accepts(item),
    insert: (item, index) => this.insert(item, index),
    reorder: (from, to) => this.reorder(from, to),
    remove: (index) => this.take(index),
  })

  connect(): void {
    this.placeTargets.forEach((place) => this.learn(this.button(place)))
    this.formation = this.placeTargets.map((place) => cardOf(this.button(place))).filter((card) => card.ref !== "")
    this.loaded = this.draft()
    this.sortable.connect(this.queueTarget)
    this.sheet = new DeckSheet(this.element, this.referenceValue, this.budgetValue, this.stringsValue)
    this.guard.connect()
    this.render()
    this.sheet.intro()
  }

  disconnect(): void {
    this.sortable.disconnect()
    this.guard.disconnect()
  }

  collectionListTargetConnected(list: HTMLElement): void {
    this.sortable.attach(list)
  }

  collectionListTargetDisconnected(list: HTMLElement): void {
    this.sortable.detach(list)
  }

  entryTargetConnected(button: HTMLElement): void {
    this.learn(button)
    this.restyleEntry(button)
    if (!this.entryTargets.some((entry) => entry.tabIndex === 0))
      this.rove(this.entryTargets.find((entry) => !entry.hidden))
  }

  entryTargetDisconnected(button: HTMLElement): void {
    const chosen = this.selection
    if (chosen && "entry" in chosen && chosen.entry === button && !button.isConnected && this.element.isConnected)
      this.select(null)
  }

  pick(event: Event): void {
    if (this.sortable.consumeClick()) return
    const button = event.currentTarget as HTMLElement
    const index = this.indexOf(button)
    const chosen = this.selection
    if (index === -1)
      return this.select(chosen && "entry" in chosen && chosen.entry === button ? null : { entry: button })
    if (index >= this.formation.length) return this.select(null)
    this.select(chosen && "place" in chosen && chosen.place === index ? null : { place: index })
  }

  outside(event: Event): void {
    const target = event.target as Node
    if (!this.actionsHost || !target.isConnected) return
    if (this.actionsHost.contains(target) || this.dockTarget.contains(target)) return
    this.select(null)
  }

  clear(): void {
    const host = this.actionsHost
    if (!host) return
    const refocus = host.contains(document.activeElement) || this.dockTarget.contains(document.activeElement)
    this.select(null)
    if (refocus) host.querySelector<HTMLElement>(".deck-place, .deck-entry__button")?.focus()
  }

  advance(): void {
    this.shift(-1)
  }

  retreat(): void {
    this.shift(1)
  }

  remove(): void {
    const index = this.chosenPlace()
    if (index === null) return
    this.take(index)
    this.button(this.placeTargets[index]!).focus()
  }

  add(): void {
    const chosen = this.selection
    if (!chosen || !("entry" in chosen)) return
    if (this.refused(cardOf(chosen.entry))) return
    this.insert(chosen.entry, this.formation.length)
    chosen.entry.focus()
  }

  hover(event: Event): void {
    this.hovered = cardOf(event.currentTarget as HTMLElement)
    this.render()
  }

  unhover(): void {
    this.hovered = null
    this.render()
  }

  retitle(): void {
    const name = this.nameTarget.value
    writeText(this.titleTarget, name)
    this.guard.changed()
    if (this.hasDeleteTitleTarget)
      writeText(this.deleteTitleTarget, t(this.stringsValue.deleteTitle ?? "", { deck: name }))
  }

  leave(): void {
    this.guard.release()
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

  private draft(): string {
    return JSON.stringify([this.nameTarget.value.trim(), this.formation.map((card) => card.ref)])
  }

  private button(place: HTMLElement): HTMLElement {
    return place.querySelector<HTMLElement>(".deck-place")!
  }

  private indexOf(button: HTMLElement): number {
    return this.placeTargets.findIndex((place) => place.contains(button))
  }

  private learn(button: HTMLElement): void {
    const ref = button.dataset.ref
    const face = button.querySelector<HTMLElement>(".deck-face")
    if (ref && face) this.faces.set(ref, face)
  }

  private chosenPlace(): number | null {
    const chosen = this.selection
    return chosen && "place" in chosen && chosen.place < this.formation.length ? chosen.place : null
  }

  private refused(card: Card): boolean {
    const refusal = addRefusal(this.formation, card)
    if (refusal) this.say(refusal === "full" ? "full" : "gameInDeck")
    return refusal !== null
  }

  private accepts(item: HTMLElement): boolean {
    const button = item.querySelector<HTMLElement>(".deck-entry__button")
    return button !== null && addRefusal(this.formation, cardOf(button)) === null
  }

  private insert(item: HTMLElement, index: number): void {
    const button = item.matches(".deck-entry__button") ? item : item.querySelector<HTMLElement>(".deck-entry__button")
    if (!button) return
    const card = cardOf(button)
    this.learn(button)
    this.formation = inserted(this.formation, index, card)
    this.selection = null
    this.say("filled", {
      card: card.title,
      position: index + 1,
      total: costOf(this.formation),
      budget: this.budgetValue,
    })
  }

  private reorder(from: number, to: number): void {
    const card = this.formation[from]
    if (!card || from === to) return this.render()
    this.formation = moved(this.formation, from, to)
    this.say("moved", { card: card.title, position: to + 1 })
  }

  private take(index: number): void {
    this.formation = removed(this.formation, index)
    this.selection = null
    this.say("emptied", { position: index + 1, total: costOf(this.formation), budget: this.budgetValue })
  }

  private shift(step: number): void {
    const from = this.chosenPlace()
    const to = from === null ? -1 : from + step
    if (from === null || to < 0 || to >= this.formation.length) return
    this.selection = { place: to }
    this.reorder(from, to)
    // The face's actions or the dock's, whichever this width shows: focusing a hidden button does nothing.
    const move = `[data-deck-move="${step < 0 ? "advance" : "retreat"}"] button`
    for (const host of [this.placeTargets[to]!, this.dockTarget]) host.querySelector<HTMLElement>(move)?.focus()
  }

  private select(selection: Selection): void {
    this.selection = selection
    if (!selection) this.hovered = null
    this.render()
  }

  private say(key: string, vars: Vars = {}): void {
    this.message = t(this.stringsValue[key] ?? "", vars)
    this.render()
  }

  private render(): void {
    const places = placesOf(this.formation)
    this.guard.changed()
    this.placeTargets.forEach((place, index) => this.renderPlace(place, index, places[index] ?? null))
    this.placeFieldTargets.forEach((field, index) => writeValue(field, places[index]?.ref ?? ""))
    this.sheet?.show(places, this.preview())
    const over = costOf(places) > this.budgetValue
    writeDisabled(this.saveTarget.querySelector("button"), over)
    writeHidden(this.overTarget, !over)
    writeText(this.statusTarget, this.message)
    this.renderSelection()
    this.entryTargets.forEach((entry) => this.restyleEntry(entry))
  }

  private chosenCard(): Card | null {
    return this.selection && "entry" in this.selection ? cardOf(this.selection.entry) : null
  }

  private preview(card = this.hovered ?? this.chosenCard()): Preview | null {
    if (!card || addRefusal(this.formation, card)) return null
    return { index: this.formation.length, card }
  }

  private renderPlace(place: HTMLElement, index: number, card: Card | null): void {
    const button = this.button(place)
    const next = this.preview(this.chosenCard())
    const ghost = next?.index === index ? next.card : null
    const drawn = (card ?? ghost)?.ref ?? ""
    if ((button.dataset.face ?? button.dataset.ref ?? "") !== drawn) {
      const face = this.faces.get(drawn)
      button.querySelector(".deck-place__face")!.replaceChildren(...(face ? [face.cloneNode(true)] : []))
      button.dataset.face = drawn
    }
    if ((button.dataset.ref ?? "") !== (card?.ref ?? "")) Object.assign(button.dataset, cardData(card))
    writeData(place, "ghost", ghost ? "" : null)
    writeData(place, "filled", card ? "" : null)
    const label = card ? this.stringsValue.placeFilled : this.stringsValue.placeEmpty
    writeAttribute(button, "aria-label", t(label ?? "", { card: card?.title ?? "", position: index + 1 }))
    writeAttribute(button, "aria-pressed", String(this.chosenPlace() === index))
  }

  private renderSelection(): void {
    const chosen = this.selection
    const place = this.chosenPlace()
    const host =
      place !== null ? this.placeTargets[place]! : chosen && "entry" in chosen ? chosen.entry.closest("li") : null
    if (host !== this.actionsHost) {
      this.actionsHost?.querySelector(".deck-actions")?.remove()
      if (this.actionsHost) delete this.actionsHost.dataset.selected
      const template = place !== null ? this.placeActionsTarget : this.entryActionsTarget
      host?.append(template.content.cloneNode(true))
      if (host) host.dataset.selected = ""
      this.actionsHost = host
    }
    if (place !== null && host) writeMoves(host, this.formation, place, this.stringsValue)
    writeDock(this.dockTarget, this.formation, this.dockChoice(), this.budgetValue, this.stringsValue)
    if (chosen && "entry" in chosen && host) {
      writeFlag(
        host.querySelector(".deck-actions button")!,
        "aria-disabled",
        addRefusal(this.formation, cardOf(chosen.entry)) !== null,
      )
    }
  }

  private dockChoice(): Chosen {
    const place = this.chosenPlace()
    if (place !== null) return { place }
    const card = this.chosenCard()
    return card && { card }
  }

  private restyleEntry(button: HTMLElement): void {
    const strings = this.stringsValue
    const { refusal, over } = entryLook(this.formation, cardOf(button), this.budgetValue)
    const entry = button.closest("li")!
    writeData(entry, "refusal", refusal)
    const stamp =
      refusal === "too_expensive"
        ? t(strings.tooExpensiveBy ?? "", { over })
        : refusal
          ? (strings.gameInDeck ?? "")
          : ""
    writeText(entry.querySelector(".deck-entry__stamp"), stamp)
    const chosen = this.selection
    writeAttribute(button, "aria-pressed", String(chosen !== null && "entry" in chosen && chosen.entry === button))
  }
}
