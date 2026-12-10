import { Controller } from "@hotwired/stimulus"
import {
  draftFor,
  draftOf,
  fill,
  forgetDraft,
  laneFull,
  pluralForm,
  refusal,
  remaining,
  type Draft,
  type Turn,
} from "../lib/duel_lanes"
import { laneStops, paint, readTurn, rove, shownCards, type LaneBoard } from "../lib/duel_lanes_board"
import { CardDrag, laneAt, pointReticle } from "../lib/duel_lanes_drag"

type StreamDetail = { newStream: Element; render: (stream: Element) => void | Promise<void> }

type SubmitDetail = {
  formSubmission: { formElement: HTMLFormElement }
  success: boolean
  fetchResponse?: { redirected: boolean }
}

let focusAcrossBoards: { token: string; key: string } | null = null

const currentBoard = () => document.getElementById("duel-board")

const stale = (incoming: HTMLElement) =>
  Number(incoming.dataset.moveNumber) <= Number(currentBoard()?.dataset.moveNumber)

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
    "notice",
    "lead",
    "trail",
  ]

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
  declare readonly noticeTarget: HTMLElement
  declare readonly leadTargets: HTMLElement[]
  declare readonly trailTargets: HTMLElement[]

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

  connect(): void {
    this.turn = readTurn(this.board(), {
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
    this.restoreFocus()
  }

  disconnect(): void {
    this.drag?.end()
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
    this.focus(open, this.targetTargets)
  }

  placeAt(event: Event): void {
    const lane = Number((event.currentTarget as HTMLElement).dataset.lane)
    if (this.draft.selected !== null) this.place(this.draft.selected, lane)
  }

  takeBack(event: Event): void {
    if (this.draft.sending) return
    this.say("")
    const index = Number((event.currentTarget as HTMLElement).dataset.index)
    this.draft.layout = this.draft.layout.filter((placed) => placed.index !== index)
    this.draft.selected = null
    this.paint()
    this.focus(
      this.cardTargets.find((card) => Number(card.dataset.index) === index),
      shownCards(this.board()),
    )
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
    const step = { ArrowLeft: -1, ArrowRight: 1 }[event.key]
    if (!step) return
    const items = this.groupOf(event.currentTarget as HTMLElement)
    const from = items.indexOf(event.target as HTMLElement)
    if (from < 0) return
    event.preventDefault()
    this.focus(items[(from + step + items.length) % items.length], items)
  }

  escape(event: KeyboardEvent): void {
    if (event.key !== "Escape") return
    this.say("")
    if (this.drag?.active) {
      event.preventDefault()
      return this.drag.cancel()
    }
    const index = this.draft.selected
    if (index === null) return
    event.preventDefault()
    this.draft.selected = null
    this.paint()
    this.focus(
      this.cardTargets.find((card) => Number(card.dataset.index) === index),
      shownCards(this.board()),
    )
  }

  reveal(): void {
    const button = this.revealTarget
    if (button.hasAttribute("aria-disabled") || this.draft.sending) return
    this.say("")
    this.draft.sending = true
    this.draft.selected = null
    this.fillForm()
    this.focusHand()
    this.paint()
    this.awaitAnswer(this.formTarget, this.tokenValue)
    this.formTarget.requestSubmit()
  }

  press(event: PointerEvent): void {
    const card = event.currentTarget as HTMLButtonElement
    this.dragged = false
    if (event.button !== 0 || this.inert(card)) return
    this.drag?.end()
    const drag = new CardDrag(card, event, {
      started: () => {
        this.say("")
        this.draft.selected = drag.index
      },
      moved: (x, y) => this.dragOver(drag, x, y),
      dropped: (x, y) => this.drop(drag.index, x, y),
      cancelled: () => {
        this.dragged = true
        this.draft.selected = null
        this.paint()
      },
      ended: () => {
        this.drag = null
        this.aimed = null
        this.reticleTarget.hidden = true
      },
    })
    this.drag = drag
  }

  beforeStream(event: Event): void {
    const detail = (event as CustomEvent<StreamDetail>).detail
    if (detail.newStream.getAttribute("target") !== "duel-board") return
    const incoming = detail.newStream.querySelector("template")?.content.querySelector<HTMLElement>("#duel-board")
    if (!incoming) return
    if (stale(incoming)) return event.preventDefault()
    const render = detail.render
    detail.render = async (stream) => {
      if (this.drag && incoming.dataset.turn && incoming.dataset.turn === this.element.dataset.turn)
        await this.drag.done
      else this.drag?.cancel()
      if (stale(incoming)) return
      this.rememberFocus()
      await render(stream)
    }
  }

  private dragOver(drag: CardDrag, x: number, y: number): void {
    this.aimed = laneAt(this.laneTargets, x, y)
    this.paint()
    const locked = this.aimed !== null && !laneFull(this.turn, this.draft.layout, this.aimed)
    pointReticle(this.reticleTarget, drag.card, x, y, locked)
  }

  private drop(index: number, x: number, y: number): void {
    this.dragged = true
    window.setTimeout(() => (this.dragged = false))
    const lane = laneAt(this.laneTargets, x, y)
    if (lane !== null && this.place(index, lane)) return
    this.draft.selected = null
    this.paint()
  }

  private place(index: number, lane: number): boolean {
    this.say("")
    const refused = refusal(this.turn, this.draft.layout, index, lane)
    if (refused) {
      this.sayRefusal(refused)
      return false
    }
    const after = this.cardTargets.findIndex((card) => Number(card.dataset.index) === index)
    this.draft.layout.push({ index, lane })
    this.draft.selected = null
    this.aimed = null
    this.paint()
    const cards = this.cardTargets
    const next = [...cards.slice(after + 1), ...cards.slice(0, after)].find((card) => !card.hidden)
    this.focus(next ?? this.revealTarget, next ? shownCards(this.board()) : [])
    return true
  }

  private sayRefusal(refused: "turn_full" | "lane_full" | "over_budget"): void {
    const words = this.noticeTarget.dataset
    if (refused === "turn_full") this.say(words.three!)
    if (refused !== "over_budget") return
    const left = remaining(this.turn, this.draft.layout)
    const forms = { zero: words.overZero!, one: words.overOne!, other: words.overOther! }
    this.say(fill(forms[pluralForm(left)], { n: String(left) }))
  }

  private say(sentence: string): void {
    this.noticeTarget.textContent = sentence
  }

  private inert(card: HTMLElement): boolean {
    return !this.openValue || this.draft.sending || card.getAttribute("aria-disabled") === "true"
  }

  private paint(): void {
    this.element.toggleAttribute("data-sending", this.draft.sending)
    paint(this.board(), {
      turn: this.turn,
      lead: this.leadValue,
      layout: this.draft.layout,
      held: this.draft.selected,
      aimed: this.aimed,
      sending: this.draft.sending,
      committed: this.element.querySelector(".lanes-card--committed") !== null,
    })
  }

  private board(): LaneBoard {
    return {
      side: this.sideTargets,
      lane: this.laneTargets,
      mine: this.mineTargets,
      card: this.cardTargets,
      laid: this.laidTargets,
      targets: this.hasTargetsTarget ? this.targetsTarget : null,
      target: this.targetTargets,
      budget: this.hasBudgetTarget ? this.budgetTarget : null,
      reveal: this.hasRevealTarget ? this.revealTarget : null,
      lead: this.leadTargets,
      trail: this.trailTargets,
    }
  }

  private groupOf(container: HTMLElement): HTMLElement[] {
    if (this.hasTargetsTarget && container === this.targetsTarget) return this.targetTargets
    return this.mineTargets.includes(container) ? laneStops(container) : shownCards(this.board())
  }

  private focus(item: HTMLElement | undefined, group: HTMLElement[]): void {
    if (!item) return
    item.focus()
    if (group.includes(item)) rove(group)
  }

  private focusHand(): void {
    const cards = shownCards(this.board())
    const stop = cards.find((card) => card.tabIndex === 0) ?? cards[0]
    if (stop) stop.focus()
    else this.revealTarget.focus()
  }

  private fillForm(): void {
    this.formTarget.querySelectorAll("input[name^='cards']").forEach((input) => input.remove())
    for (const { index, lane } of this.draft.layout) {
      const field = this.fieldTarget.content.cloneNode(true) as DocumentFragment
      field.querySelector<HTMLInputElement>("[name='cards[][card]']")!.value = String(index)
      field.querySelector<HTMLInputElement>("[name='cards[][lane]']")!.value = String(lane)
      this.formTarget.append(field)
    }
  }

  private awaitAnswer(form: HTMLFormElement, token: string): void {
    const { application, identifier } = this
    const answered = (event: Event): void => {
      const { formSubmission, success, fetchResponse } = (event as CustomEvent<SubmitDetail>).detail
      if (formSubmission.formElement !== form) return
      document.removeEventListener("turbo:submit-end", answered)
      const draft = draftOf(token)
      if (!draft || (success && fetchResponse && !fetchResponse.redirected)) return
      draft.sending = false
      draft.failed = !fetchResponse
      const board = currentBoard()
      const controller = board && application.getControllerForElementAndIdentifier(board, identifier)
      ;(controller as { refresh?: () => void } | null)?.refresh?.()
    }
    document.addEventListener("turbo:submit-end", answered)
  }

  private rememberFocus(): void {
    const focused = document.activeElement as HTMLElement | null
    if (!focused || !currentBoard()?.contains(focused)) return
    focusAcrossBoards = {
      token: this.tokenValue,
      key: focused.closest<HTMLElement>("[data-focus-key]")?.dataset.focusKey ?? "",
    }
  }

  private restoreFocus(): void {
    if (focusAcrossBoards?.token !== this.tokenValue) return
    const key = focusAcrossBoards.key
    focusAcrossBoards = null
    const kept = this.element.querySelector<HTMLElement>(`[data-focus-key="${key}"]`)
    if (kept && !kept.hidden && !kept.closest("[hidden]")) return kept.focus()
    const fallback = shownCards(this.board())[0] ?? this.element.querySelector<HTMLElement>("[data-focus-key='reveal']")
    fallback?.focus()
  }
}
