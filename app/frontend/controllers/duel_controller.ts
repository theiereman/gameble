import { Controller } from "@hotwired/stimulus"
import { openDialog } from "../lib/dialog"
import { dispatchGameble } from "../lib/events"
import { motionReduced } from "../lib/motion"
import {
  aimWith,
  canShoot,
  choose,
  idle,
  IMPACT_CAP,
  impactPlan,
  incomingMoveNumber,
  isAiming,
  isStale,
  SETTLE_MS,
  shotOf,
  targetAt,
  targetField,
  type Aim,
  type Point,
  type Shot,
  type Step,
} from "../lib/duel"
import { cardOf, centre, rectsOf, settle } from "../lib/duel_motion"
import type DuelCardController from "./duel_card_controller"
import type { CardRef, DragDetail } from "./duel_card_controller"
import type DuelImpactController from "./duel_impact_controller"
import type DuelReticleController from "./duel_reticle_controller"

type StreamDetail = { newStream: Element; render: (stream: Element) => Promise<void> | void }

export default class extends Controller<HTMLElement> {
  static targets = ["banner", "options", "form", "card", "target", "shoot", "details", "sheetBody"]
  static values = { moveNumber: Number, sheet: String }
  static outlets = ["duel-card", "duel-reticle", "duel-impact"]

  declare readonly bannerTarget: HTMLElement
  declare readonly hasOptionsTarget: boolean
  declare readonly optionsTarget: HTMLElement
  declare readonly hasFormTarget: boolean
  declare readonly formTarget: HTMLFormElement
  declare readonly cardTarget: HTMLInputElement
  declare readonly targetTarget: HTMLInputElement
  declare readonly shootTarget: HTMLButtonElement
  declare readonly detailsTargets: HTMLTemplateElement[]
  declare readonly sheetBodyTarget: HTMLElement
  declare readonly moveNumberValue: number
  declare readonly sheetValue: string
  declare readonly duelCardOutlets: DuelCardController[]
  declare readonly hasDuelReticleOutlet: boolean
  declare readonly duelReticleOutlet: DuelReticleController
  declare readonly hasDuelImpactOutlet: boolean
  declare readonly duelImpactOutlet: DuelImpactController

  private aiming: Aim = idle
  private dragging = false
  private resting = ""
  private playing: Promise<void> = Promise.resolve()

  connect(): void {
    this.resting = this.bannerTarget.textContent ?? ""
  }

  tap(event: CustomEvent<CardRef>): void {
    const { side, index, front } = event.detail
    if (isAiming(this.aiming) && side === "theirs" && front) {
      this.aiming = choose(this.aiming, index)
      this.render()
    } else if (isAiming(this.aiming) && side === "mine") {
      this.aiming = aimWith(index)
      this.render()
    } else {
      this.openDetails(event.target as HTMLElement, side, index)
    }
  }

  drag(event: CustomEvent<DragDetail>): void {
    const { phase, index, x, y } = event.detail
    if (phase === "cancel") return this.cancel()
    if (!this.dragging) this.sheet()?.close()
    this.dragging = phase === "move"
    const at = { x, y }
    const hit = targetAt(this.targetBoxes(), at)
    this.aiming = hit === null ? aimWith(index) : choose(aimWith(index), hit)
    this.render()
    if (phase === "end") return this.drop()
    const from = this.centreOf("mine", index)
    const box = hit === null ? null : this.targetBoxes().find((each) => each.token === hit)
    if (from && this.hasDuelReticleOutlet) {
      this.duelReticleOutlet.follow(from, at, box ? { x: (box.left + box.right) / 2, y: box.top } : null)
    }
  }

  aim(event: Event & { params: { card: number } }): void {
    this.sheet()?.close()
    this.aiming = aimWith(String(event.params.card))
    this.render()
  }

  cancel(): void {
    if (!isAiming(this.aiming)) return
    this.aiming = idle
    this.dragging = false
    for (const card of this.duelCardOutlets) card.release()
    if (this.hasDuelReticleOutlet) this.duelReticleOutlet.retract()
    this.render()
  }

  beforeStream(event: Event): void {
    const detail = (event as CustomEvent<StreamDetail>).detail
    const incoming = incomingMoveNumber(detail.newStream)
    if (incoming !== null && isStale(this.moveNumberValue, incoming)) return event.preventDefault()
    const shot = shotOf(detail.newStream)
    const plan = shot ? impactPlan(shot, motionReduced()) : []
    if (!shot || plan.length === 0 || !this.hasDuelImpactOutlet) return
    const render = detail.render
    detail.render = (stream) => {
      this.playing = this.playing.then(async () => {
        if (!this.element.isConnected) return void (await render(stream))
        const before = rectsOf(this.element)
        await this.play(shot, plan)
        await render(stream)
        settle(document, before)
      })
      return this.playing
    }
  }

  private async play(shot: Shot, plan: readonly Step[]): Promise<void> {
    const sweep = plan.find((step) => step.name === "line")
    const from = this.centreOf(shot.byMe ? "mine" : "theirs", shot.card)
    const to = this.centreOf(shot.byMe ? "theirs" : "mine", shot.target)
    const steps = plan.filter((step) => step.name !== "line")
    const staged = async (): Promise<void> => {
      if (sweep && from && to && this.hasDuelReticleOutlet) await this.duelReticleOutlet.sweep(from, to, sweep.ms)
      await this.duelImpactOutlet.play(shot, steps)
    }
    await Promise.race([staged(), new Promise((resolve) => window.setTimeout(resolve, IMPACT_CAP - SETTLE_MS))])
    for (const animation of this.element.getAnimations({ subtree: true })) animation.cancel()
  }

  private drop(): void {
    if (!canShoot(this.aiming)) return this.cancel()
    this.formTarget.requestSubmit()
    if (this.hasDuelReticleOutlet) this.duelReticleOutlet.hide()
  }

  private centreOf(side: string, index: string): Point | null {
    const card = cardOf(this.element, side, index)
    return card ? centre(card.getBoundingClientRect()) : null
  }

  private targetBoxes() {
    return this.duelCardOutlets.filter((card) => card.ref.side === "theirs" && card.ref.front).map((card) => card.box())
  }

  private sheet(): HTMLDialogElement | null {
    return document.getElementById(this.sheetValue) as HTMLDialogElement | null
  }

  private openDetails(opener: HTMLElement, side: string, index: string): void {
    const template = this.detailsTargets.find((each) => each.dataset.side === side && each.dataset.index === index)
    const sheet = this.sheet()
    if (!template || !sheet) return
    this.sheetBodyTarget.replaceChildren(template.content.cloneNode(true))
    openDialog(sheet, opener)
    dispatchGameble("gameble:sheet-shown", { shown: true })
    this.sheetBodyTarget.querySelector<HTMLElement>("button")?.focus()
  }

  private option(card: string, target: string): HTMLElement | null {
    if (!this.hasOptionsTarget) return null
    return this.optionsTarget.querySelector<HTMLElement>(`li[data-card="${card}"][data-target="${target}"]`)
  }

  private render(): void {
    const { card, target } = this.aiming
    for (const each of this.duelCardOutlets) this.renderCard(each)
    this.bannerTarget.textContent = this.bannerText()
    if (!this.hasFormTarget) return
    this.formTarget.hidden = !isAiming(this.aiming) || this.dragging
    this.cardTarget.value = card ?? ""
    this.targetTarget.value = targetField(target)
    this.shootTarget.disabled = !canShoot(this.aiming)
    const chosen = card !== null && target !== null ? this.option(card, target) : null
    this.shootTarget.textContent =
      chosen?.dataset.shoot ?? this.shootTarget.dataset.rest ?? this.shootTarget.textContent
  }

  private renderCard(each: DuelCardController): void {
    const { side, index, front } = each.ref
    const aimed = this.aiming.card !== null
    const targetable = aimed && side === "theirs" && front
    const shown = targetable && this.aiming.card !== null ? this.option(this.aiming.card, index) : null
    each.show({
      shooter: aimed && side === "mine" && index === this.aiming.card,
      targetable,
      locked: targetable && index === this.aiming.target,
      figure: shown ? Array.from(shown.children, (part) => part.cloneNode(true)) : null,
    })
  }

  private bannerText(): string {
    const { card, target } = this.aiming
    if (card === null) return this.resting
    const chosen = target === null ? null : this.option(card, target)
    if (chosen) return chosen.dataset.line ?? this.resting
    const any = this.hasOptionsTarget ? this.optionsTarget.querySelector<HTMLElement>(`li[data-card="${card}"]`) : null
    return any?.dataset.aiming ?? this.resting
  }
}
