import { Controller } from "@hotwired/stimulus"
import { refusalWords, writeDock, type Chosen } from "../lib/deck_dock"
import {
  cardData,
  cardOf,
  costOf,
  mayRemove,
  placesOf,
  pointsOver,
  previewed,
  refusal,
  removed,
  type Card,
  type Formation,
  type Rules,
} from "../lib/deck_editor"
import { entryName, outcomeWords } from "../lib/deck_words"
import { DeckSheet } from "../lib/deck_sheet"
import { DeckSortable } from "../lib/deck_sortable"
import {
  writeAttribute,
  writeData,
  writeDisabled,
  writeFlag,
  writeHidden,
  writeText,
  writeValue,
} from "../lib/dom_writes"
import { rove, roveKey } from "../lib/deck_rover"
import { t, type Vars } from "../lib/i18n"
import { LeaveGuard } from "../lib/leave_guard"

type Strings = Record<string, string>

// The chosen card: a place of the deck by its number from 0, or a card of the collection.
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
  static values = { rules: Object, strings: Object, unsaved: Boolean }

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
  declare readonly rulesValue: Rules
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
  private dragged: Card | null = null
  private sheet: DeckSheet | null = null
  private message = ""
  private readonly faces = new Map<string, HTMLElement>()
  private readonly sortable = new DeckSortable(this.element, {
    lifted: (item) => this.lift(item),
    dropped: () => this.offer(null),
    drop: (item, place) => this.place(item, place),
    remove: (index) => this.take(index),
  })

  connect(): void {
    this.placeTargets.forEach((place) => this.learn(this.button(place)))
    this.formation = this.placeTargets.map((place) => cardOf(this.button(place))).filter((card) => card.ref !== "")
    this.loaded = this.draft()
    this.sortable.connect(this.queueTarget)
    this.sheet = new DeckSheet(this.element, this.rulesValue, this.stringsValue)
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
    const first = this.entryTargets.find((entry) => !entry.hidden)
    if (!this.entryTargets.some((entry) => entry.tabIndex === 0)) rove(this.entryTargets, first)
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
    if (index === -1) return this.pickEntry(button, chosen)
    if (chosen && "entry" in chosen) return this.put(cardOf(chosen.entry), index)
    const again = chosen && "place" in chosen && chosen.place === index
    this.select(index < this.formation.length && !again ? { place: index } : null)
  }

  outside(event: Event): void {
    const target = event.target as Node
    if (!this.actionsHost || !target.isConnected) return
    if (this.actionsHost.contains(target) || this.dockTarget.contains(target)) return
    if (target instanceof Element && target.closest(".deck-place, .deck-entry__button")) return
    this.select(null)
  }

  clear(): void {
    const host = this.actionsHost
    if (!host) return
    const refocus = host.contains(document.activeElement) || this.dockTarget.contains(document.activeElement)
    this.select(null)
    if (refocus) host.querySelector<HTMLElement>(".deck-place, .deck-entry__button")?.focus()
  }

  remove(): void {
    const index = this.chosenPlace()
    if (index === null) return
    this.take(index)
    this.button(this.placeTargets[Math.min(index, this.formation.length)]!).focus()
  }

  add(): void {
    const chosen = this.selection
    if (!chosen || !("entry" in chosen)) return
    this.put(cardOf(chosen.entry), this.formation.length)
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
    roveKey(event, this.entryTargets)
  }

  focusEntry(event: FocusEvent): void {
    rove(this.entryTargets, event.currentTarget as HTMLElement)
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

  private pickEntry(button: HTMLElement, chosen: Selection): void {
    const place = this.chosenPlace()
    if (place !== null) return this.put(cardOf(button), place)
    this.select(chosen && "entry" in chosen && chosen.entry === button ? null : { entry: button })
  }

  // A card onto a place of the deck: it takes the place of the card there, or joins the deck from an empty place.
  private put(card: Card, place: number): void {
    const replacing = place < this.formation.length ? place : null
    const refused = refusal(this.formation, card, this.rulesValue, replacing)
    if (refused) return this.refuse(refused)
    const old = replacing === null ? null : this.formation[replacing]!
    this.formation = previewed(this.formation, card, this.rulesValue, replacing)!
    this.selection = null
    const total = costOf(this.formation)
    this.say(old ? "replaces" : "joins", {
      card: card.title,
      old: old?.title ?? "",
      total,
      budget: this.rulesValue.budget,
    })
  }

  private place(item: HTMLElement, place: number | null): void {
    const button = item.matches(".deck-entry__button") ? item : item.querySelector<HTMLElement>(".deck-entry__button")
    if (!button) return
    this.learn(button)
    this.put(cardOf(button), place ?? this.formation.length)
  }

  private refuse(code: NonNullable<ReturnType<typeof refusal>>): void {
    this.message = refusalWords(code, this.stringsValue)
    this.render()
  }

  private take(index: number): void {
    const card = this.formation[index]
    if (!card) return
    if (!mayRemove(this.formation, this.rulesValue)) {
      this.message = t(this.stringsValue.keepMinimum ?? "", { required: this.rulesValue.required })
      return this.render()
    }
    this.formation = removed(this.formation, index)
    this.selection = null
    this.say("leaves", { card: card.title, total: costOf(this.formation), budget: this.rulesValue.budget })
  }

  private lift(item: HTMLElement | null): void {
    this.select(null)
    const button = item?.querySelector<HTMLElement>(".deck-entry__button")
    this.offer(button ? cardOf(button) : null)
  }

  private offer(card: Card | null): void {
    this.dragged = card
    this.render()
  }

  private select(selection: Selection): void {
    this.selection = selection
    if (!selection) this.hovered = null
    this.message = ""
    this.render()
  }

  private say(key: string, vars: Vars = {}): void {
    this.message = t(this.stringsValue[key] ?? "", vars)
    this.render()
  }

  // The card the deck is being offered: dragged, chosen in the collection or hovered.
  private candidate(): Card | null {
    const chosen = this.selection
    return this.dragged ?? (chosen && "entry" in chosen ? cardOf(chosen.entry) : this.hovered)
  }

  private render(): void {
    const rules = this.rulesValue
    const places = placesOf(this.formation, rules)
    this.guard.changed()
    this.placeTargets.forEach((place, index) => this.renderPlace(place, index, places[index] ?? null))
    this.placeFieldTargets.forEach((field, index) => writeValue(field, places[index]?.ref ?? ""))
    const candidate = this.candidate()
    const replacing = this.chosenPlace()
    const preview = candidate && previewed(this.formation, candidate, rules, this.chosenPlace())
    this.sheet?.show(places, preview ? placesOf(preview, rules) : null)
    const over = costOf(places) > rules.budget
    writeDisabled(this.saveTarget.querySelector("button"), over)
    writeHidden(this.overTarget, !over)
    writeText(
      this.overTarget,
      t(this.stringsValue.overBudget ?? "", { count: pointsOver(this.formation, rules), budget: rules.budget }),
    )
    writeText(this.statusTarget, this.message)
    this.renderSelection()
    this.entryTargets.forEach((entry) => this.restyleEntry(entry))
  }

  private renderPlace(place: HTMLElement, index: number, card: Card | null): void {
    const button = this.button(place)
    const drawn = card?.ref ?? ""
    if ((button.dataset.face ?? button.dataset.ref ?? "") !== drawn) {
      const face = this.faces.get(drawn)
      button.querySelector(".deck-place__face")!.replaceChildren(...(face ? [face.cloneNode(true)] : []))
      button.dataset.face = drawn
    }
    if ((button.dataset.ref ?? "") !== drawn) Object.assign(button.dataset, cardData(card))
    writeData(place, "filled", card ? "" : null)
    const strings = this.stringsValue
    const empty = index < this.rulesValue.required ? strings.placeEmptyRequired : strings.placeEmptyOptional
    const label = card ? t(strings.placeFilled ?? "", { card: card.title, cost: card.cost }) : (empty ?? "")
    writeAttribute(button, "aria-label", label)
    writeAttribute(button, "aria-pressed", String(this.chosenPlace() === index))
    this.renderOutcome(place, index, card)
  }

  // What the offered card would do from this place: the cost the deck would have, or the reason it cannot.
  private renderOutcome(place: HTMLElement, index: number, held: Card | null): void {
    const candidate = this.candidate()
    const replacing = held ? index : null
    const code = candidate && refusal(this.formation, candidate, this.rulesValue, replacing)
    const outcome = place.querySelector(".deck-place__outcome")
    writeData(place, "refusal", code || null)
    if (!candidate || (held && candidate.ref === held.ref)) return writeText(outcome, "")
    writeText(outcome, outcomeWords(this.stringsValue, this.formation, this.rulesValue, candidate, replacing))
  }

  private renderSelection(): void {
    const chosen = this.selection
    const place = this.chosenPlace()
    const host =
      place !== null ? this.placeTargets[place]! : chosen && "entry" in chosen ? chosen.entry.closest("li") : null
    const template =
      place !== null
        ? mayRemove(this.formation, this.rulesValue)
          ? this.placeActionsTarget
          : null
        : this.entryActionsTarget
    const kind = place !== null ? "place" : "entry"
    if (host !== this.actionsHost || (host && (host.dataset.actions ?? "") !== (template ? kind : ""))) {
      this.actionsHost?.querySelector(".deck-actions")?.remove()
      if (this.actionsHost) {
        delete this.actionsHost.dataset.selected
        delete this.actionsHost.dataset.actions
      }
      if (host && template) host.append(template.content.cloneNode(true))
      if (host) host.dataset.selected = ""
      if (host && template) host.dataset.actions = kind
      this.actionsHost = host
    }
    writeDock(this.dockTarget, this.formation, this.dockChoice(), this.rulesValue, this.stringsValue)
    if (chosen && "entry" in chosen && host) {
      const add = host.querySelector(".deck-actions button")
      if (add) writeFlag(add, "aria-disabled", refusal(this.formation, cardOf(chosen.entry), this.rulesValue) !== null)
    }
  }

  private dockChoice(): Chosen {
    const place = this.chosenPlace()
    if (place !== null) return { place }
    const chosen = this.selection
    return chosen && "entry" in chosen ? { card: cardOf(chosen.entry) } : null
  }

  private restyleEntry(button: HTMLElement): void {
    const strings = this.stringsValue
    const card = cardOf(button)
    const replacing = this.chosenPlace()
    const code = refusal(this.formation, card, this.rulesValue, replacing)
    const entry = button.closest("li")!
    writeData(entry, "refusal", code)
    writeText(entry.querySelector(".deck-entry__stamp"), refusalWords(code, strings))
    const name = entryName(strings, card, button.dataset.season ?? "", this.formation, this.rulesValue, replacing)
    writeAttribute(button, "aria-label", name)
    const chosen = this.selection
    writeAttribute(button, "aria-pressed", String(chosen !== null && "entry" in chosen && chosen.entry === button))
  }
}
