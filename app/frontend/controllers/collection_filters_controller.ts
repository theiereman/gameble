import { Controller } from "@hotwired/stimulus"
import {
  type ChipGroup,
  clearedAddress,
  clearedField,
  clearScopeOf,
  countOf,
  countsByGroup,
  groupNames,
  isHiddenList,
  priceGroup,
  PRICE_BOUNDS,
  PRICE_GROUP,
  reloadOnChange,
  reloadsSets,
  RESULTS_FRAME,
  RESULTS_STATUS,
  SEARCH_PAUSE_MS,
  SET_KIND_FIELD,
  SET_OPTIONS_FRAME,
  SORT_FIELD,
  submitToFrame,
  totalOf,
} from "../lib/collection_filters"
import { isRangeAtBound } from "../lib/range_slider"
import "../lib/turbo"
import { opensElsewhere } from "../lib/screen"
import { Debounce, summaryOf } from "../lib/set_search"

const ALL_STATE = "all"
const CLEAR_LINK = "a[data-clears-filters]"

export default class extends Controller<HTMLFormElement> {
  static targets = [
    "search",
    "count",
    "number",
    "group",
    "clear",
    "setQuery",
    "setStatus",
    "pastilleCount",
    "sheetStatus",
  ]

  declare readonly searchTarget: HTMLInputElement
  declare readonly countTarget: HTMLElement
  declare readonly hasCountTarget: boolean
  declare readonly numberTarget: HTMLElement
  declare readonly hasNumberTarget: boolean
  declare readonly pastilleCountTargets: HTMLElement[]
  declare readonly sheetStatusTargets: HTMLElement[]
  declare readonly clearTarget: HTMLElement
  declare readonly hasClearTarget: boolean
  declare readonly groupTargets: HTMLElement[]
  declare readonly hasSearchTarget: boolean
  declare readonly setQueryTarget: HTMLInputElement
  declare readonly hasSetQueryTarget: boolean
  declare readonly setStatusTarget: HTMLElement
  declare readonly hasSetStatusTarget: boolean

  private timer: number | undefined
  private readonly setsTyping = new Debounce(SEARCH_PAUSE_MS)

  disconnect(): void {
    window.clearTimeout(this.timer)
    this.setsTyping.cancel()
  }

  changed(event: Event): void {
    const field = this.mirrored(event.target as HTMLInputElement)
    const reload = reloadOnChange(field)
    if (reload === "sets") this.submitSets()
    if (reload !== "grid") return
    this.setsTyping.cancel()

    const state = this.groupTargets.find((group) => group.dataset.group === "state")
    if (state && state.contains(field)) {
      const boxes = this.boxes(state)
      if (field.checked) {
        const everything = field.value === ALL_STATE
        for (const other of boxes)
          if (other !== field && (other.value === ALL_STATE) !== everything) other.checked = false
      }
      if (!boxes.some((b) => b.checked)) {
        const fallback = boxes.find((b) => b.value === (state.dataset.default ?? ALL_STATE))
        if (fallback) fallback.checked = true
      }
    }
    this.refresh()
    if (PRICE_BOUNDS.includes(field.name)) this.submitUnlessAppliedMeanwhile()
    else this.submit()
  }

  typed(event: Event): void {
    if ((event as InputEvent).isComposing) return
    if (this.hasSetQueryTarget && event.target === this.setQueryTarget) {
      this.setsTyping.call(() => this.submitSets())
      return
    }
    if (!this.hasSearchTarget || event.target !== this.searchTarget) return
    this.refresh()
    window.clearTimeout(this.timer)
    this.timer = window.setTimeout(() => this.submit(), SEARCH_PAUSE_MS)
  }

  setKeydown(event: KeyboardEvent): void {
    if (event.key !== "Enter" || event.isComposing) return
    event.preventDefault()
    this.submitSets()
  }

  submitted(event: SubmitEvent): void {
    if (reloadsSets(event.submitter)) this.setsTyping.cancel()
    else window.clearTimeout(this.timer)
  }

  setsLoaded(event: Event): void {
    const frame = event.target
    if (!(frame instanceof HTMLElement) || frame.id !== SET_OPTIONS_FRAME || !this.hasSetStatusTarget) return

    this.setStatusTarget.textContent = summaryOf(frame.querySelector("[data-set-filter-summary]")?.textContent)
  }

  clear(event: Event): void {
    const link = event.target instanceof Element ? event.target.closest<HTMLAnchorElement>(CLEAR_LINK) : null
    if (!link || event.defaultPrevented || opensElsewhere(event)) return
    event.preventDefault()

    const scope = clearScopeOf(link.dataset.clearsFilters)
    const fields = this.inputs()
    const state = this.groupTargets.find((group) => group.dataset.group === "state")
    const defaults = {
      state: state?.dataset.default ?? ALL_STATE,
      setKind: fields.find((field) => field.type === "radio" && field.name === SET_KIND_FIELD)?.value,
    }
    for (const field of fields) {
      const cleared = clearedField(field, scope, defaults)
      if (cleared === "removed") field.remove()
      else if (cleared) Object.assign(field, cleared)
    }
    window.clearTimeout(this.timer)
    this.refresh()
    const sort = fields.find((field) => field.type === "hidden" && field.name === SORT_FIELD)?.value
    window.Turbo.visit(clearedAddress(link.href, sort), {
      frame: RESULTS_FRAME,
      action: link.dataset.turboAction === "replace" ? "replace" : "advance",
    })
    if (scope === "all" && this.hasSetQueryTarget) this.submitSets()
    else this.setsTyping.cancel()
  }

  resultsLoaded(event: Event): void {
    if (!(event.target instanceof HTMLElement) || event.target.id !== RESULTS_FRAME) return

    const results = document.getElementById(RESULTS_STATUS)?.textContent ?? ""
    for (const status of this.sheetStatusTargets) status.textContent = results
    this.refresh()
  }

  // A bound changes as its field loses focus, often to the Apply button, whose own submit then cancels this one.
  private submitUnlessAppliedMeanwhile(): void {
    window.clearTimeout(this.timer)
    this.timer = window.setTimeout(() => this.submit(), SEARCH_PAUSE_MS)
  }

  private submit(): void {
    window.clearTimeout(this.timer)
    this.element.requestSubmit()
  }

  private submitSets(): void {
    this.setsTyping.cancel()
    submitToFrame(this.element, document.createElement("button"), SET_OPTIONS_FRAME)
  }

  private inputs(): HTMLInputElement[] {
    return Array.from(this.element.elements).filter((field) => field instanceof HTMLInputElement)
  }

  private mirrored(field: HTMLInputElement): HTMLInputElement {
    const original = this.originalOf(field)
    if (!original) return field
    original.checked = field.checked
    return original
  }

  private originalOf(mirror: HTMLInputElement): HTMLInputElement | undefined {
    const name = mirror.dataset.mirrors
    return name ? this.inputs().find((field) => field.name === name) : undefined
  }

  private syncMirrors(): void {
    for (const field of this.inputs()) {
      const original = this.originalOf(field)
      if (original) field.checked = original.checked
    }
  }

  private boxes(group: HTMLElement): HTMLInputElement[] {
    return Array.from(group.querySelectorAll<HTMLInputElement>('input[type="checkbox"]'))
  }

  private narrowingRadios(group: HTMLElement): HTMLInputElement[] {
    return Array.from(group.querySelectorAll<HTMLInputElement>('input[type="radio"]:checked')).filter(
      (radio) => radio.name !== SET_KIND_FIELD && radio.value !== "",
    )
  }

  private chipGroup(group: HTMLElement): ChipGroup {
    const name = group.dataset.group ?? ""
    if (name === PRICE_GROUP) return this.priceChips(group)
    const ranges = Array.from(group.querySelectorAll<HTMLInputElement>('input[type="range"]'))
    const moved = ranges.filter((range) => !isRangeAtBound(range))
    const checked = [...this.boxes(group).filter((b) => b.checked), ...this.narrowingRadios(group), ...moved].map(
      (field) => field.value,
    )
    return name === "state" ? { name, checked, fallback: group.dataset.default ?? ALL_STATE } : { name, checked }
  }

  private priceChips(group: HTMLElement): ChipGroup {
    const sort = group.querySelector<HTMLInputElement>('input[name="sort"]:checked')?.value ?? ""
    const bound = (name: string) => group.querySelector<HTMLInputElement>(`input[name="${name}"]`)?.value ?? ""
    return priceGroup(sort, bound("min_price"), bound("max_price"))
  }

  private refresh(): void {
    this.syncMirrors()
    const counts = countsByGroup(this.groupTargets.map((group) => this.chipGroup(group)))
    const count = totalOf(counts)
    if (this.hasNumberTarget) this.numberTarget.textContent = String(count)
    if (this.hasCountTarget) this.countTarget.hidden = count === 0
    for (const badge of this.pastilleCountTargets) {
      const chosen = countOf(counts, groupNames(badge.dataset.groups))
      const number = badge.querySelector("[data-pastille-number]")
      if (number) number.textContent = String(chosen)
      badge.hidden = chosen === 0
    }
    if (!this.hasClearTarget) return
    const searching = this.hasSearchTarget && this.searchTarget.value.trim() !== ""
    this.clearTarget.hidden = count === 0 && !searching && !this.inputs().some(isHiddenList)
  }
}
