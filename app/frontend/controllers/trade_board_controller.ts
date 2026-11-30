import { Controller } from "@hotwired/stimulus"
import { openDialog } from "../lib/dialog"
import {
  currentIndex,
  currentScreenLabel,
  currentScreenLabels,
  recordEntry,
  sessionTrailStorage,
} from "../lib/history_trail"
import { holdLiveRefresh } from "../lib/live_refresh_hold"
import { opensElsewhere, type Intent } from "../lib/screen"
import { serverTemplate } from "../lib/server_html"
import { cloneContent } from "../lib/templates"
import {
  adopted,
  bySide,
  changed,
  clearFilters,
  closePicker,
  draftSides,
  edit,
  moveActive,
  openPicker,
  place,
  removeLine,
  restore,
  sendable,
  setFilter,
  setLineQuantity,
  setPickQuantity,
  showMore,
  start,
  togglePick,
  type BoardState,
  type PickerFilters,
  type BySide,
  type Side,
  type SideFilter,
} from "../lib/trade_board"
import { forgetDraft, readDraft, saveDraft } from "../lib/trade_board_draft"
import { faceLoader, facesUrl, fetchFaces, type FaceLoader } from "../lib/trade_board_faces"
import { indexFrom, lineFrom, priceNode, type IndexedCard } from "../lib/trade_board_markup"
import { swapStage, type SwapStage } from "../lib/trade_board_swap_stage"
import { pickerScreenOf, sideViewOf, type BoardStrings } from "../lib/trade_board_views"
import type TradeBoardPickerController from "./trade_board_picker_controller"
import type { MoveIntent, PickSource } from "./trade_board_picker_controller"
import type TradeBoardSendController from "./trade_board_send_controller"
import type TradeBoardSideController from "./trade_board_side_controller"
import type { PriceFor, SideIntent } from "./trade_board_side_controller"

type SideFocus = { side: Side; key: string | null; preventScroll?: boolean }

export class TradeBoardController extends Controller<HTMLElement> {
  static targets = ["index", "price", "line", "face", "heading", "editButton", "undoDialog"]
  static values = {
    editing: Boolean,
    focus: String,
    forget: String,
    draftKey: String,
    prefilled: Boolean,
    counterUrl: String,
    boardUrl: String,
    facesUrl: String,
    facesBatch: Number,
    swap: Boolean,
    strings: Object,
  }
  static outlets = ["trade-board-side", "trade-board-picker", "trade-board-send"]

  declare readonly indexTargets: HTMLElement[]
  declare readonly priceTargets: HTMLTemplateElement[]
  declare readonly lineTargets: HTMLElement[]
  declare readonly faceTargets: HTMLTemplateElement[]
  declare readonly hasHeadingTarget: boolean
  declare readonly headingTarget: HTMLElement
  declare readonly editButtonTargets: HTMLElement[]
  declare readonly hasUndoDialogTarget: boolean
  declare readonly undoDialogTarget: HTMLDialogElement
  declare readonly editingValue: boolean
  declare readonly focusValue: string
  declare readonly forgetValue: string
  declare readonly draftKeyValue: string
  declare prefilledValue: boolean
  declare readonly counterUrlValue: string
  declare readonly boardUrlValue: string
  declare readonly facesUrlValue: string
  declare readonly facesBatchValue: number
  declare swapValue: boolean
  declare readonly stringsValue: BoardStrings
  declare readonly tradeBoardSideOutlets: TradeBoardSideController[]
  declare readonly hasTradeBoardPickerOutlet: boolean
  declare readonly tradeBoardPickerOutlet: TradeBoardPickerController
  declare readonly hasTradeBoardSendOutlet: boolean
  declare readonly tradeBoardSendOutlet: TradeBoardSendController

  private state?: BoardState
  private swap!: SwapStage
  private faces = new Map<string, HTMLTemplateElement>()
  private loader!: FaceLoader
  private index: BySide<ReadonlyMap<string, IndexedCard>> = bySide(() => new Map())

  private readonly faceFor = (key: string): DocumentFragment | null => {
    const template = this.faces.get(key)
    return template ? cloneContent(template) : null
  }

  private priceFor(side: Side): PriceFor {
    return (key) => priceNode(this.priceTargets, this.index[side].get(key)?.price ?? null)
  }

  private readonly beforeCache = (): void => {
    if (this.state) this.apply(closePicker(this.state))
  }

  private readonly morphed = (): void => {
    if (!this.state) return
    this.seedFaces()
    this.loader = this.newLoader()
    this.state = this.startFromMarkup(this.state.filters)
    this.render()
    this.persist()
  }

  initialize(): void {
    this.swap = swapStage(this.element, () => this.reflectHold())
    this.loader = this.newLoader()
  }

  private newLoader(): FaceLoader {
    return faceLoader({
      known: this.faces,
      batch: this.facesBatchValue,
      load: (keys) => fetchFaces({ url: facesUrl(this.facesUrlValue, keys) }),
      onFaces: (arrived) => this.receiveFaces(arrived),
    })
  }

  connect(): void {
    if (this.forgetValue) forgetDraft(this.forgetValue)
    this.seedFaces()
    this.state = this.startFromMarkup()
    document.addEventListener("turbo:before-cache", this.beforeCache)
    document.addEventListener("turbo:morph", this.morphed)
    this.render()
    this.persist()
    this.focusOnArrival()
    this.playSwapOnce()
  }

  disconnect(): void {
    document.removeEventListener("turbo:before-cache", this.beforeCache)
    document.removeEventListener("turbo:morph", this.morphed)
    this.swap.stop()
    holdLiveRefresh(this.element, false)
    this.state = undefined
  }

  tradeBoardSideOutletConnected(outlet: TradeBoardSideController): void {
    if (this.state) this.renderSide(this.state, outlet)
  }

  tradeBoardPickerOutletConnected(outlet: TradeBoardPickerController): void {
    if (this.state) this.renderPicker(this.state, outlet)
  }

  tradeBoardSendOutletConnected(outlet: TradeBoardSendController): void {
    if (this.state) outlet.render(!sendable(this.state))
  }

  edit(event: Event): void {
    if (opensElsewhere(event) || !this.state || !this.indexed) return
    event.preventDefault()
    this.apply(edit(this.state), () => this.focusSide({ side: "own", key: null }))
    this.replaceUrl(this.counterUrlValue)
  }

  undo(event: Event): void {
    if (opensElsewhere(event) || !this.state) return
    event.preventDefault()
    const opener = (event.target as Element | null)?.closest<HTMLElement>("a, button")
    if (changed(this.state) && this.hasUndoDialogTarget && opener) {
      openDialog(this.undoDialogTarget, opener)
      return
    }
    this.restore()
  }

  restore(): void {
    if (!this.state) return
    if (this.hasUndoDialogTarget && this.undoDialogTarget.open) this.undoDialogTarget.close()
    this.apply(restore(this.state), () => this.editButtonTargets[0]?.querySelector<HTMLElement>("a, button")?.focus())
    this.replaceUrl(this.boardUrlValue)
  }

  abandon(): void {
    if (this.storedDraftKey) forgetDraft(this.storedDraftKey)
  }

  send(): void {
    if (!this.prefilledValue) return
    this.adopt()
    this.persist()
  }

  removeLine({ detail: { side, key } }: Intent<SideIntent>): void {
    if (!this.state) return
    const lines = this.state.lines[side]
    const following = lines[lines.findIndex((line) => line.key === key) + 1]?.key ?? null
    this.apply(removeLine(this.state, side, key), () => this.focusSide({ side, key: following }))
  }

  setLineQuantity({ detail: { side, key, quantity } }: Intent<SideIntent & { quantity: number }>): void {
    if (this.state) this.apply(setLineQuantity(this.state, side, key, quantity))
  }

  openPicker({ detail: { side } }: Intent<{ side: Side }>): void {
    if (this.state) this.apply(openPicker(this.state, side), () => this.picker()?.focusActive())
  }

  togglePick({ detail: { key } }: Intent<{ key: string }>): void {
    if (this.state) this.apply(togglePick(this.state, key))
  }

  setPickQuantity({ detail: { key, quantity } }: Intent<{ key: string; quantity: number }>): void {
    if (this.state) this.apply(setPickQuantity(this.state, key, quantity))
  }

  setFilter({ detail }: Intent<SideFilter>): void {
    if (this.state) this.apply(setFilter(this.state, detail), () => this.picker()?.scrollToResults())
  }

  clearFilters(): void {
    if (!this.state) return
    this.apply(clearFilters(this.state), () => {
      this.picker()?.scrollToTop()
      this.picker()?.focusSearch()
    })
  }

  showMore(): void {
    if (this.state) this.apply(showMore(this.state))
  }

  moveActive(event: Intent<MoveIntent>): void {
    if (!this.state) return
    const next = moveActive(this.state, event.detail.key, event.detail.columns)
    if (next === this.state) return
    event.preventDefault()
    this.apply(next, () => this.picker()?.focusActive())
  }

  place(): void {
    const side = this.state?.picker?.side
    if (this.state && side) this.apply(place(this.state), () => this.focusSide({ side, key: null }))
  }

  closePicker(): void {
    const side = this.state?.picker?.side
    if (this.state && side) this.apply(closePicker(this.state), () => this.focusSide({ side, key: null }))
  }

  private apply(next: BoardState, then?: () => void): void {
    if (next === this.state) return
    this.state = next
    this.render()
    then?.()
    this.persist()
  }

  private startFromMarkup(filters?: BySide<PickerFilters>): BoardState {
    const catalogue = bySide((side) =>
      indexFrom(this.indexTargets.find((index) => index.dataset.side === side)?.textContent),
    )
    this.index = bySide((side) => new Map(catalogue[side].map((card) => [card.key, card])))
    const received = bySide((side) =>
      this.lineTargets.filter((line) => line.dataset.side === side).map((line) => lineFrom(line.dataset)),
    )
    return start({ catalogue, received, editing: this.editingValue, draft: readDraft(this.storedDraftKey), filters })
  }

  private seedFaces(): void {
    for (const face of this.faceTargets) {
      const key = face.dataset.key
      if (key && !this.faces.has(key)) this.faces.set(key, face)
    }
  }

  private receiveFaces(arrived: Readonly<Record<string, string>>): void {
    const faces = Object.entries(arrived)
    if (faces.length === 0) return
    for (const [key, html] of faces) this.faces.set(key, serverTemplate(html))
    this.render()
  }

  private requestFaces(keys: readonly string[]): void {
    if (this.facesUrlValue && keys.length > 0) this.loader.request(keys)
  }

  private render(): void {
    const state = this.state
    if (!state) return
    this.element.toggleAttribute("data-editing", state.editing)
    this.element.classList.toggle("trade-board--editing", state.editing)
    this.reflectHold()
    for (const outlet of this.tradeBoardSideOutlets) this.renderSide(state, outlet)
    const picker = this.picker()
    if (picker) this.renderPicker(state, picker)
  }

  private persist(): void {
    if (this.prefilledValue && this.state && changed(this.state)) this.adopt()
    const state = this.state
    if (!state) return
    const key = this.storedDraftKey
    if (key && this.indexed) {
      if (changed(state)) saveDraft(key, draftSides(state))
      else forgetDraft(key)
    }
    if (this.hasTradeBoardSendOutlet) this.tradeBoardSendOutlet.render(!sendable(state))
  }

  private adopt(): void {
    if (!this.state) return
    this.prefilledValue = false
    this.state = adopted(this.state)
    for (const line of this.lineTargets) line.remove()
    this.replaceUrl(this.boardUrlValue)
  }

  private get indexed(): boolean {
    return this.indexTargets.length > 0
  }

  private get storedDraftKey(): string {
    return this.prefilledValue ? "" : this.draftKeyValue
  }

  private reflectHold(): void {
    const busy = this.swap.playing || (this.state !== undefined && (this.state.editing || this.state.picker !== null))
    holdLiveRefresh(this.element, busy)
  }

  private picker(): TradeBoardPickerController | null {
    return this.hasTradeBoardPickerOutlet ? this.tradeBoardPickerOutlet : null
  }

  private renderSide(state: BoardState, outlet: TradeBoardSideController): void {
    outlet.render(sideViewOf(state, outlet.side, this.stringsValue), this.faceFor, this.priceFor(outlet.side))
    this.requestFaces(state.lines[outlet.side].map((line) => line.key))
  }

  private renderPicker(state: BoardState, outlet: TradeBoardPickerController): void {
    const screen = pickerScreenOf(state, this.stringsValue)
    const side = screen?.side ?? "own"
    const source: PickSource = {
      faceFor: this.faceFor,
      priceFor: this.priceFor(side),
      cardFor: (key) => this.index[side].get(key),
    }
    outlet.render(screen, source)
    if (!screen) return
    this.requestFaces(screen.picks.map((pick) => pick.key))
    this.requestFaces(screen.ahead)
  }

  private focusSide({ side, key, preventScroll = false }: SideFocus): void {
    this.tradeBoardSideOutlets.find((outlet) => outlet.side === side)?.focus(key, preventScroll)
  }

  private focusOnArrival(): void {
    if (this.focusValue === "heading" && this.hasHeadingTarget) this.headingTarget.focus({ preventScroll: true })
    else if (this.focusValue === "side") this.focusSide({ side: "own", key: null, preventScroll: true })
  }

  private playSwapOnce(): void {
    if (!this.swapValue) return
    this.swapValue = false
    if (document.documentElement.hasAttribute("data-turbo-preview")) return
    this.swap.play()
  }

  private replaceUrl(url: string): void {
    if (!url) return
    const next = new URL(url, window.location.href)
    if (next.pathname + next.search === window.location.pathname + window.location.search) return
    window.history.replaceState(window.history.state, "", next)
    recordEntry(currentIndex(), next.pathname, sessionTrailStorage(), currentScreenLabel(), currentScreenLabels())
  }
}

export default TradeBoardController
