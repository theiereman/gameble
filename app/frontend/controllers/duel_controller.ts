import { Controller } from "@hotwired/stimulus"
import { motionReduced } from "../lib/motion"
import {
  aimWith,
  canShoot,
  choose,
  idle,
  incomingMoveNumber,
  isAiming,
  isPresence,
  isStale,
  PLAY_CAP,
  shotOf,
  tapOn,
  targetAt,
  targetField,
  type Aim,
  type Point,
  type Shot,
} from "../lib/duel"
import { playImpact } from "../lib/duel_impact"
import { closeLayer, openLayer, type Layer } from "../lib/duel_juice"
import { calm, threaten } from "../lib/duel_lives"
import { cardOf, centre, rectsOf, settle } from "../lib/duel_motion"
import { celebrate, swapBanner } from "../lib/duel_reveal"
import type DuelCardController from "./duel_card_controller"
import type { CardRef, DragDetail } from "./duel_card_controller"
import type DuelReticleController from "./duel_reticle_controller"

type StreamDetail = { newStream: Element; render: (stream: Element) => Promise<void> | void }

const LAYER_LINGER_MS = 1600
let boardsStreaming = 0

export default class extends Controller<HTMLElement> {
  static targets = ["banner", "options", "form", "card", "target", "shoot", "preview", "juice", "result"]
  static values = { moveNumber: Number }
  static outlets = ["duel-card", "duel-reticle"]

  declare readonly bannerTarget: HTMLElement
  declare readonly hasOptionsTarget: boolean
  declare readonly optionsTarget: HTMLElement
  declare readonly hasFormTarget: boolean
  declare readonly formTarget: HTMLFormElement
  declare readonly cardTarget: HTMLInputElement
  declare readonly targetTarget: HTMLInputElement
  declare readonly shootTarget: HTMLButtonElement
  declare readonly hasPreviewTarget: boolean
  declare readonly previewTarget: HTMLElement
  declare readonly moveNumberValue: number
  declare readonly duelCardOutlets: DuelCardController[]
  declare readonly hasDuelReticleOutlet: boolean
  declare readonly duelReticleOutlet: DuelReticleController
  declare readonly hasJuiceTarget: boolean
  declare readonly juiceTarget: HTMLTemplateElement
  declare readonly hasResultTarget: boolean
  declare readonly resultTarget: HTMLElement

  private aiming: Aim = idle
  private dragging = false
  private resting: Node[] = []
  private said: string | null = null
  private playing: Promise<void> = Promise.resolve()

  connect(): void {
    this.resting = Array.from(this.bannerTarget.childNodes)
    const entering = boardsStreaming === 0
    boardsStreaming = Math.max(0, boardsStreaming - 1)
    if (motionReduced()) return
    if (entering) this.element.setAttribute("data-entering", "")
    if (this.hasResultTarget && this.hasJuiceTarget) celebrate(this.resultTarget, this.juiceTarget)
  }

  tap(event: CustomEvent<CardRef>): void {
    if (!this.hasFormTarget) return
    const next = tapOn(this.aiming, event.detail)
    if (next === this.aiming) return
    if (!isAiming(next)) return this.cancel()
    this.aiming = next
    this.render()
    // Where the stylesheet offers no Shoot button, picking a target is the shot.
    if (canShoot(next) && getComputedStyle(this.shootTarget).display === "none") this.drop()
  }

  drag(event: CustomEvent<DragDetail>): void {
    const { phase, index, x, y } = event.detail
    if (phase === "cancel") return this.cancel()
    this.dragging = phase === "move"
    const at = { x, y }
    const hit = targetAt(this.targetBoxes(), at)
    this.aiming = hit === null ? aimWith(index) : choose(aimWith(index), hit)
    this.render()
    if (phase === "end") return this.drop()
    const from = this.centreOf("mine", index)
    if (from && this.hasDuelReticleOutlet) this.duelReticleOutlet.follow(from, at, hit !== null)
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
    const render = detail.render
    if (isPresence(detail.newStream)) {
      detail.render = (stream) => this.playing.then(() => render(stream))
      return
    }
    const incoming = incomingMoveNumber(detail.newStream)
    if (incoming !== null && isStale(this.moveNumberValue, incoming)) return event.preventDefault()
    if (detail.newStream.getAttribute("target") === "duel-board") boardsStreaming++
    const shot = shotOf(detail.newStream)
    const content = detail.newStream.querySelector("template")?.content
    const juice = content?.querySelector<HTMLTemplateElement>("template[data-duel-target=juice]")
    if (!shot || !juice || motionReduced()) return
    const plate = content?.querySelector<HTMLTemplateElement>("template[data-duel-target=incoming]")?.content ?? null
    detail.render = (stream) => {
      this.playing = this.playing.then(async () => {
        const layer = this.element.isConnected ? openLayer(juice) : null
        if (!layer) return void (await render(stream))
        const before = rectsOf(this.element)
        await this.play(shot, layer, plate)
        await render(stream)
        const board = document.getElementById("duel-board")
        closeLayer(layer, LAYER_LINGER_MS)
        if (board) await settle(board, before, layer)
      })
      return this.playing
    }
  }

  private async play(shot: Shot, layer: Layer, incoming: DocumentFragment | null): Promise<void> {
    const reticle = this.hasDuelReticleOutlet ? this.duelReticleOutlet : null
    const stage = {
      board: this.element,
      banner: this.bannerTarget,
      layer,
      incoming,
      sweep: (from: Point, to: Point) => reticle?.sweep(from, to),
      retract: () => reticle?.retract(),
    }
    await Promise.race([playImpact(stage, shot), new Promise((resolve) => window.setTimeout(resolve, PLAY_CAP))])
    for (const animation of this.element.getAnimations({ subtree: true })) animation.cancel()
  }

  private drop(): void {
    if (!canShoot(this.aiming)) return this.cancel()
    this.formTarget.requestSubmit()
    this.formTarget.removeAttribute("data-aiming")
    this.renderPreview(null)
    if (this.hasDuelReticleOutlet) this.duelReticleOutlet.retract()
    for (const card of this.duelCardOutlets) {
      const { side, index } = card.ref
      card.show({
        shooter: side === "mine" && index === this.aiming.card,
        targetable: false,
        locked: false,
        figure: null,
      })
    }
    calm(this.element)
  }

  private centreOf(side: string, index: string): Point | null {
    const card = cardOf(this.element, side, index)
    return card ? centre(card.getBoundingClientRect()) : null
  }

  private targetBoxes() {
    return this.duelCardOutlets.filter((card) => card.ref.side === "theirs" && card.ref.front).map((card) => card.box())
  }

  private option(card: string, target: string): HTMLElement | null {
    if (!this.hasOptionsTarget) return null
    return this.optionsTarget.querySelector<HTMLElement>(`li[data-card="${card}"][data-target="${target}"]`)
  }

  private render(): void {
    const { card, target } = this.aiming
    for (const each of this.duelCardOutlets) this.renderCard(each)
    this.renderBanner()
    this.renderThreat()
    if (!this.hasFormTarget) return
    this.formTarget.toggleAttribute("data-aiming", isAiming(this.aiming) && !this.dragging)
    this.cardTarget.value = card ?? ""
    this.targetTarget.value = targetField(target)
    this.shootTarget.disabled = !canShoot(this.aiming)
    const chosen = card !== null && target !== null ? this.option(card, target) : null
    this.shootTarget.textContent =
      chosen?.dataset.shoot ?? this.shootTarget.dataset.rest ?? this.shootTarget.textContent
    this.renderPreview(chosen)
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
      figure: shown
        ? Array.from(shown.children)
            .filter((part) => !(part instanceof HTMLTemplateElement))
            .map((part) => part.cloneNode(true))
        : null,
    })
  }

  private renderThreat(): void {
    const { card, target } = this.aiming
    const chosen = card !== null && target !== null ? this.option(card, target) : null
    threaten(this.element, "theirs", Number(chosen?.dataset.damage ?? 0))
    threaten(this.element, "mine", Number(chosen?.dataset.riposte ?? 0))
  }

  private renderPreview(chosen: HTMLElement | null): void {
    if (!this.hasPreviewTarget) return
    const preview = chosen?.querySelector<HTMLTemplateElement>("template[data-preview]")
    this.previewTarget.replaceChildren(...(preview ? [preview.content.cloneNode(true)] : []))
    this.previewTarget.hidden = !preview
    this.element.toggleAttribute("data-previewing", !!preview)
  }

  private renderBanner(): void {
    const text = this.bannerText()
    if (text === this.said) return
    this.said = text
    swapBanner(this.bannerTarget, text === null ? this.resting : [text])
  }

  // Null stands for the banner as the server rendered it.
  private bannerText(): string | null {
    const { card, target } = this.aiming
    if (card === null) return null
    const chosen = target === null ? null : this.option(card, target)
    if (chosen) return chosen.dataset.line ?? null
    const any = this.hasOptionsTarget ? this.optionsTarget.querySelector<HTMLElement>(`li[data-card="${card}"]`) : null
    return any?.dataset.aiming ?? null
  }
}
