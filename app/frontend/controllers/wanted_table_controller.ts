import { Controller } from "@hotwired/stimulus"
import { writeChecked, writeDisabled, writeHidden } from "../lib/dom_writes"
import { FiguresFeed } from "../lib/figures_feed"
import type { Template } from "../lib/i18n"
import {
  choose,
  pending,
  setDuration,
  setStart,
  start,
  type Choice,
  type Picked,
  type Totals,
  type WantedTableState,
} from "../lib/wanted_table"
import type WantedDockController from "./wanted_dock_controller"

export type WantedStrings = {
  amount: string
  entrusted: Template
  listed: Template
  allEntrust: string
  status: string
  overCap: Template
  overSlots: Template
}

const CHOICES: readonly Choice[] = ["auction", "entrust"]

function choiceInputs(line: HTMLElement): HTMLInputElement[] {
  return Array.from(line.querySelectorAll<HTMLInputElement>('input[type="radio"][name$="[choice]"]'))
}

function pickedFrom(line: HTMLElement): Picked {
  const checked = choiceInputs(line).find((input) => input.checked)?.value
  const duration =
    line.querySelector<HTMLInputElement>('input[type="radio"][name$="[duration_hours]"]:checked')?.value ?? ""
  return {
    choice: CHOICES.find((choice) => choice === checked) ?? null,
    start: line.querySelector<HTMLInputElement>('input[name$="[starting_price]"]')?.value ?? "",
    duration,
  }
}

export default class WantedTableController extends Controller<HTMLFormElement> {
  static targets = ["line"]
  static values = {
    locale: String,
    previewUrl: String,
    totals: Object,
    strings: Object,
    focus: String,
  }
  static outlets = ["wanted-dock"]

  declare readonly lineTargets: HTMLElement[]
  declare readonly localeValue: string
  declare readonly previewUrlValue: string
  declare readonly totalsValue: Totals
  declare readonly stringsValue: WantedStrings
  declare readonly focusValue: string
  declare readonly hasWantedDockOutlet: boolean
  declare readonly wantedDockOutlet: WantedDockController

  private state?: WantedTableState
  private submitting = false
  private totals?: Totals
  private feed?: FiguresFeed<Totals>

  // Esc here closes an overlay and nothing else: it never drops the choices nor leaves the screen.
  private readonly guardEscape = (event: KeyboardEvent): void => {
    if (
      event.key !== "Escape" ||
      !this.state ||
      document.querySelector("dialog[open], [popover]:not([popover=manual]):popover-open") ||
      !pending(this.state)
    )
      return
    event.preventDefault()
    event.stopPropagation()
  }

  connect(): void {
    const picked = Object.fromEntries(this.lineTargets.map((line) => [line.dataset.ref ?? "", pickedFrom(line)]))
    this.state = start(picked)
    this.totals = this.totalsValue
    this.feed = new FiguresFeed<Totals>(this.previewUrlValue, (totals) => {
      this.totals = totals
      this.render()
    })
    document.addEventListener("keydown", this.guardEscape, true)
    this.render()
    this.focusOnArrival()
  }

  disconnect(): void {
    document.removeEventListener("keydown", this.guardEscape, true)
    this.feed?.stop()
    this.feed = undefined
    this.state = undefined
  }

  wantedDockOutletConnected(): void {
    this.render()
  }

  choose(event: Event): void {
    const input = event.target as HTMLInputElement
    const choice = CHOICES.find((each) => each === input.value)
    const ref = this.refOf(input)
    if (this.state && choice && ref) this.apply(choose(this.state, ref, choice), true)
  }

  typeStart(event: Event): void {
    const input = event.target as HTMLInputElement
    const ref = this.refOf(input)
    if (this.state && ref) this.apply(setStart(this.state, ref, input.value), false)
  }

  pickDuration(event: Event): void {
    const input = event.target as HTMLInputElement
    const ref = this.refOf(input)
    if (this.state && ref) this.apply(setDuration(this.state, ref, input.value), null)
  }

  // Enter in a field never submits: the form's first submit button entrusts every line.
  holdEnter(event: KeyboardEvent): void {
    if (event.target instanceof HTMLInputElement) event.preventDefault()
  }

  // A double activation submits once.
  submit(event: SubmitEvent): void {
    if (this.submitting) event.preventDefault()
    this.submitting = true
  }

  released(): void {
    this.submitting = false
  }

  // The server works the dock's figures out from the form: a choice is asked at once, a price being typed once it rests.
  private apply(next: WantedTableState, now: boolean | null): void {
    if (next === this.state) return
    this.state = next
    this.render()
    if (now !== null) this.feed?.ask(this.formParams(), now)
  }

  private formParams(): URLSearchParams {
    const params = new URLSearchParams()
    for (const [name, value] of new FormData(this.element)) if (typeof value === "string") params.append(name, value)
    return params
  }

  private refOf(input: Element): string | undefined {
    return input.closest<HTMLElement>("[data-wanted-table-target~='line']")?.dataset.ref
  }

  private render(): void {
    const state = this.state
    const sums = this.totals
    if (!state || !sums) return
    for (const line of this.lineTargets) {
      const ref = line.dataset.ref ?? ""
      const picked = state.picked[ref]
      if (!picked) continue
      this.reflectLine(line, picked)
    }
    if (this.hasWantedDockOutlet) this.wantedDockOutlet.render(sums, this.stringsValue)
  }

  private reflectLine(line: HTMLElement, picked: Picked): void {
    for (const input of choiceInputs(line)) writeChecked(input, input.value === picked.choice)
    const auction = picked.choice === "auction"
    const fields = line.querySelector<HTMLElement>("[data-wanted-table-target~='auction']")
    writeHidden(fields, !auction)
    fields?.querySelectorAll<HTMLInputElement>("input").forEach((input) => writeDisabled(input, !auction))
  }

  // On arrival the heading takes focus; after a refusal, the first invalid field the server named.
  private focusOnArrival(): void {
    const target = this.focusValue ? document.getElementById(this.focusValue) : null
    if (!target) return
    const focusable = target.matches("input, button, [tabindex]")
      ? target
      : (target.querySelector<HTMLElement>("input:checked:not(:disabled)") ??
        target.querySelector<HTMLElement>("input:not(:disabled)"))
    focusable?.focus({ preventScroll: false })
  }
}
