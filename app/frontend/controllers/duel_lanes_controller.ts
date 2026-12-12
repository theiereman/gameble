import { Controller } from "@hotwired/stimulus"
import { draftFor, forgetDraft, laneFull, refusal, refusalSentence, type Draft, type Turn } from "../lib/duel_lanes"
import { CardDetails, type CardSheet } from "../lib/duel_lanes_details"
import { announce } from "../lib/duel_lanes_announce"
import { focusArrival, restoreFocus, settleFocus } from "../lib/duel_lanes_focus"
import { awaitAnswer, fillForm } from "../lib/duel_lanes_form"
import {
  arrowed,
  boardOf,
  focusStop,
  groupOf,
  laneStops,
  paint,
  readTurn,
  shownCards,
  tappedSide,
} from "../lib/duel_lanes_board"
import { dragFromHand, dragPlaced, type CardDrag, type DragHost } from "../lib/duel_lanes_drag"
import { focusResult, revealResult } from "../lib/duel_lanes_result"
import { stageReplays, type Staging } from "../lib/duel_lanes_stage_runner"
import { holdPushedBoard, refreshShownBoard } from "../lib/duel_lanes_stream"

export default class extends Controller<HTMLElement> {
  static targets = [
    "side",
    "mine",
    "lane",
    "card",
    "laid",
    "targets",
    "target",
    "budget",
    "reveal",
    "form",
    "field",
    "reticle",
    "hand",
    "notice",
    "warning",
    "lead",
    "trail",
    "replay",
    "details",
  ]

  static outlets = ["bottom-sheet"]

  static values = {
    token: String,
    budget: Number,
    spent: Number,
    mostCards: Number,
    lanePlaces: Number,
    lead: Number,
    open: Boolean,
  }

  declare readonly sideTargets: HTMLElement[]
  declare readonly mineTargets: HTMLElement[]
  declare readonly laneTargets: HTMLElement[]
  declare readonly cardTargets: HTMLButtonElement[]
  declare readonly laidTargets: HTMLTemplateElement[]
  declare readonly targetTargets: HTMLButtonElement[]
  declare readonly targetsTarget: HTMLElement
  declare readonly hasTargetsTarget: boolean
  declare readonly budgetTarget: HTMLElement
  declare readonly hasBudgetTarget: boolean
  declare readonly revealTarget: HTMLButtonElement
  declare readonly hasRevealTarget: boolean
  declare readonly formTarget: HTMLFormElement
  declare readonly fieldTarget: HTMLTemplateElement
  declare readonly reticleTarget: HTMLElement
  declare readonly handTarget: HTMLElement
  declare readonly noticeTarget: HTMLElement
  declare readonly hasNoticeTarget: boolean
  declare readonly warningTarget: HTMLElement
  declare readonly hasWarningTarget: boolean
  declare readonly leadTargets: HTMLElement[]
  declare readonly trailTargets: HTMLElement[]
  declare readonly replayTargets: HTMLTemplateElement[]
  declare readonly detailsTargets: HTMLTemplateElement[]
  declare readonly bottomSheetOutlet: CardSheet
  declare readonly hasBottomSheetOutlet: boolean

  declare readonly tokenValue: string
  declare readonly budgetValue: number
  declare readonly spentValue: number
  declare readonly mostCardsValue: number
  declare readonly lanePlacesValue: number
  declare readonly leadValue: number
  declare readonly openValue: boolean

  private turn!: Turn
  private draft: Draft = { turn: "", layout: [], selected: null, sending: false, failed: false }
  private aimed: number | null = null
  private drag: CardDrag | null = null
  private dragged = false
  private staging: Staging | null = null
  private details: CardDetails | null = null
  private ready = false

  connect(): void {
    this.turn = readTurn(boardOf(this), {
      budget: this.budgetValue,
      spent: this.spentValue,
      mostCards: this.mostCardsValue,
      lanePlaces: this.lanePlacesValue,
    })
    if (this.openValue) {
      this.draft = draftFor(this.tokenValue, this.element.dataset.turn!)
      this.draft.layout = this.draft.layout.filter((placed) =>
        this.turn.hand.some((card) => card.index === placed.index),
      )
    } else {
      forgetDraft(this.tokenValue)
    }
    this.refresh()
    this.staging = stageReplays(this.element, this.replayTargets, this.tokenValue, {
      resolved: announce,
      played: () => {
        settleFocus(this.hasRevealTarget ? this.revealTarget : null, shownCards(boardOf(this)))
        this.showResult(true)
      },
    })
    restoreFocus(this.element, this.tokenValue, shownCards(boardOf(this)))
    focusArrival(this.element, this.tokenValue)
    if (!this.staging) this.showResult(false)
    this.ready = true
    this.syncDetails()
  }

  bottomSheetOutletConnected(sheet: CardSheet): void {
    this.details?.release()
    this.details = new CardDetails(sheet, {
      root: this.element,
      templates: () => this.detailsTargets,
      shown: () => shownCards(boardOf(this)),
    })
    if (this.element.dataset.result === "shown") return focusResult(this.element, sheet)
    if (this.ready) this.syncDetails()
  }

  bottomSheetOutletDisconnected(): void {
    this.details?.release()
    this.details = null
  }

  disconnect(): void {
    this.drag?.end()
    this.abortStaging()
    this.ready = false
    this.details?.release()
    this.details = null
  }

  abortStaging(): void {
    this.staging?.abort()
  }

  refresh(): void {
    if (this.draft.failed) {
      this.draft.failed = false
      this.say(this.noticeTarget.dataset.sendFailed!)
    }
    this.paint()
  }

  pickCard(event: MouseEvent): void {
    const card = event.currentTarget as HTMLButtonElement
    if (this.inert(card) || (this.dragged && event.detail > 0)) return
    this.say("")
    const index = Number(card.dataset.index)
    const keyboard = event.detail === 0
    this.draft.selected = !keyboard && this.draft.selected === index ? null : index
    this.paint()
    if (!keyboard) return card.focus()
    const open = this.targetTargets.find((target) => !target.hasAttribute("aria-disabled"))
    focusStop(open, this.targetTargets)
  }

  placeAt(event: Event): void {
    const lane = Number((event.currentTarget as HTMLElement).dataset.lane)
    if (this.draft.selected !== null) this.place(this.draft.selected, lane)
  }

  showCard(event: Event): void {
    const card = event.currentTarget as HTMLElement
    const lane = card.closest<HTMLElement>("[data-lane]")
    if (this.draft.selected !== null && lane) return void this.place(this.draft.selected, Number(lane.dataset.lane))
    if (!this.element.hasAttribute("data-staging")) this.details?.show(card)
  }

  takeBack(event: MouseEvent): void {
    if (this.dragged && event.detail > 0) return
    this.withdraw(event.currentTarget as HTMLElement)
  }

  tapSide(event: MouseEvent): void {
    if (this.dragged && event.detail > 0) return
    const { cards, lastLaid } = tappedSide(event.currentTarget as HTMLElement)
    if (lastLaid) return this.withdraw(lastLaid)
    if (cards.length > 0 && !this.element.hasAttribute("data-staging")) this.details?.show(cards[0], cards)
  }

  private withdraw(laid: HTMLElement): void {
    if (this.draft.sending) return
    this.say("")
    const index = Number(laid.dataset.index)
    this.draft.layout = this.draft.layout.filter((placed) => placed.index !== index)
    this.draft.selected = null
    this.paint()
    this.focusHandCard(index)
  }

  aim(event: Event): void {
    if (this.drag) return
    this.aimed = Number((event.currentTarget as HTMLElement).dataset.lane)
    this.paint()
  }

  unaim(): void {
    if (this.drag || this.aimed === null) return
    this.aimed = null
    this.paint()
  }

  arrows(event: KeyboardEvent): void {
    const items = groupOf(boardOf(this), event.currentTarget as HTMLElement)
    const next = arrowed(event, items)
    if (next) focusStop(next, items)
  }

  escape(event: KeyboardEvent): void {
    if (event.key !== "Escape") return
    if (this.hasBottomSheetOutlet && this.bottomSheetOutlet.element.hasAttribute("open")) return
    this.say("")
    if (this.drag?.active) {
      event.preventDefault()
      return this.drag.cancel()
    }
    const index = this.draft.selected
    if (index === null) return
    event.preventDefault()
    this.putDown()
    this.focusHandCard(index)
  }

  reveal(): void {
    const button = this.revealTarget
    if (button.hasAttribute("aria-disabled") || this.draft.sending) return
    this.say("")
    this.draft.sending = true
    this.draft.selected = null
    fillForm(this.formTarget, this.fieldTarget, this.draft.layout)
    this.paint()
    awaitAnswer(this.formTarget, this.tokenValue, () => refreshShownBoard(this.application, this.identifier))
    this.formTarget.requestSubmit()
  }

  press(event: PointerEvent): void {
    this.lift(event.currentTarget as HTMLElement, event, dragFromHand)
  }

  pressPlaced(event: PointerEvent): void {
    this.lift(event.currentTarget as HTMLElement, event, dragPlaced)
  }

  pressSide(event: PointerEvent): void {
    const tap = event.currentTarget as HTMLElement
    const { lastLaid } = tappedSide(tap)
    if (lastLaid) this.lift(lastLaid, event, dragPlaced)
  }

  beforeStream(event: Event): void {
    holdPushedBoard(event, {
      element: this.element,
      token: this.tokenValue,
      staging: () => this.staging,
      drag: () => this.drag,
    })
  }

  // The turn clock reached 0: what is laid out goes, nothing else is played for the player.
  timeUp(): void {
    this.drag?.cancel()
    this.putDown()
    if (this.openValue && !this.draft.sending && this.draft.layout.length > 0) this.reveal()
  }

  linkLost(): void {
    this.drag?.cancel()
  }

  private syncDetails(): void {
    this.details?.sync()
    this.staging?.done.then(() => this.details?.sync())
  }

  private lift(card: HTMLElement, event: PointerEvent, start: typeof dragFromHand): void {
    this.dragged = false
    const staged = start === dragPlaced && this.element.hasAttribute("data-staging")
    if (event.button !== 0 || staged || this.inert(card)) return
    this.drag?.end()
    this.drag = start(card, event, this.dragHost())
  }

  private dragHost(): DragHost {
    return {
      lanes: this.laneTargets,
      hand: this.handTarget,
      reticle: this.reticleTarget,
      full: (lane) => laneFull(this.turn, this.draft.layout, lane),
      hold: (index) => {
        this.say("")
        this.draft.selected = index
      },
      aim: (lane) => {
        this.aimed = lane
        this.paint()
      },
      place: (index, lane) => this.place(index, lane),
      move: (index, lane) => this.move(index, lane),
      takeBack: (card) => this.withdraw(card),
      putDown: () => this.putDown(),
      swallowClick: (brief) => {
        this.dragged = true
        if (brief) window.setTimeout(() => (this.dragged = false))
      },
      ended: () => {
        this.drag = null
        this.aimed = null
      },
    }
  }

  private putDown(): void {
    this.draft.selected = null
    this.paint()
  }

  private move(index: number, lane: number): void {
    const laid = this.draft.layout
    if (laid.some((placed) => placed.index === index && placed.lane === lane)) return
    this.draft.layout = laid.filter((placed) => placed.index !== index)
    if (this.place(index, lane)) return
    this.draft.layout = laid
    this.paint()
  }

  private place(index: number, lane: number): boolean {
    this.say("")
    const refused = refusal(this.turn, this.draft.layout, index, lane)
    if (refused) {
      this.say(refusalSentence(this.noticeTarget.dataset, this.turn, this.draft.layout, refused))
      return false
    }
    this.draft.layout.push({ index, lane })
    this.draft.selected = null
    this.aimed = null
    this.paint()
    const stops = laneStops(this.laneTargets[lane - 1])
    focusStop(
      stops.find((stop) => stop.dataset.focusKey === `laid:${index}`),
      stops,
    )
    return true
  }

  private showResult(live: boolean): void {
    revealResult(this.element, this.hasBottomSheetOutlet ? this.bottomSheetOutlet : null, live)
  }

  private say(sentence: string): void {
    if (this.hasNoticeTarget) this.noticeTarget.textContent = sentence
  }

  private inert(card: HTMLElement): boolean {
    return !this.openValue || this.draft.sending || card.getAttribute("aria-disabled") === "true"
  }

  private paint(): void {
    this.element.toggleAttribute("data-sending", this.draft.sending)
    paint(boardOf(this), {
      turn: this.turn,
      lead: this.leadValue,
      layout: this.draft.layout,
      held: this.draft.selected,
      aimed: this.aimed,
      sending: this.draft.sending,
      committed: this.element.querySelector(".lanes-card--committed") !== null,
      words: { plus: this.element.dataset.plus!, minus: this.element.dataset.minus! },
    })
  }

  private focusHandCard(index: number): void {
    const card = this.cardTargets.find((candidate) => Number(candidate.dataset.index) === index)
    focusStop(card, shownCards(boardOf(this)))
  }
}
