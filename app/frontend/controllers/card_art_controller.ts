import { Controller } from "@hotwired/stimulus"
import { drawCardArt } from "../lib/card_art"
import { type Approach, drawSettled, nearNow, sighted } from "../lib/card_art/approach"
import { attachDrift } from "../lib/card_art/drift"
import { type ArtSize, artPixels, sameArtSize, type Settle, settle } from "../lib/card_art/fluid_size"
import { keepsArtThroughMorph } from "../lib/card_art/morph"
import { LEVEL, type Lean } from "../lib/card_art/planes"
import { leanArt, renderArt } from "../lib/card_art/renderer"

const NEAR_VIEWPORT = "300px"

const RESIZE_SETTLE_MS = 150

export default class extends Controller<HTMLElement> {
  static targets = ["canvas"]
  static values = {
    url: String,
    width: Number,
    height: Number,
    paletteWidth: Number,
    paletteHeight: Number,
    fluid: Boolean,
    legible: Boolean,
    depths: Array,
    drifts: Boolean,
  }

  declare readonly canvasTarget: HTMLCanvasElement
  declare readonly urlValue: string
  declare readonly widthValue: number
  declare readonly heightValue: number
  declare readonly paletteWidthValue: number
  declare readonly paletteHeightValue: number
  declare readonly fluidValue: boolean
  declare readonly legibleValue: boolean
  declare readonly depthsValue: number[]
  declare readonly driftsValue: boolean

  private abort?: AbortController
  private observer?: IntersectionObserver
  private resizeObserver?: ResizeObserver
  private resize?: Settle
  private drawn?: ArtSize
  private approach: Approach = "far"
  private stopDrifting?: () => void
  private leaned: Lean = LEVEL
  private fetchingBack = false

  connect(): void {
    // A morph refresh rewrites the canvas and the art's attributes without reconnecting the controller.
    this.element.addEventListener("turbo:before-morph-element", this.keepDrawnArt)
    this.element.addEventListener("turbo:morph-element", this.redrawMorphedArt)
    this.start()
  }

  disconnect(): void {
    this.element.removeEventListener("turbo:before-morph-element", this.keepDrawnArt)
    this.element.removeEventListener("turbo:morph-element", this.redrawMorphedArt)
    this.stop()
  }

  lean({ detail }: CustomEvent<Lean>): void {
    this.leanTo(detail)
  }

  private leanTo(lean: Lean): void {
    if (!this.drawn || this.element.dataset.art !== "drawn") return
    this.leaned = lean
    if (this.fetchingBack || this.leanPlanes(this.drawn)) return
    void this.fetchPlanesBack(this.drawn)
  }

  private leanPlanes(size: ArtSize): boolean {
    return leanArt(this.urlValue, this.canvasTarget, this.leaned, {
      ...size,
      ...this.palette(),
      depths: this.depthsValue,
    })
  }

  private async fetchPlanesBack(size: ArtSize): Promise<void> {
    const signal = this.abort?.signal
    this.fetchingBack = true
    try {
      const options = { ...size, ...this.palette(), depths: this.depthsValue, signal }
      this.element.dataset.art = await renderArt(this.urlValue, this.canvasTarget, options)
    } catch {
      return
    }
    if (signal?.aborted) return
    this.fetchingBack = false
    this.leanPlanes(size)
  }

  private readonly keepDrawnArt = (event: Event): void => {
    if (event.target !== this.element) return
    const { newElement } = (event as CustomEvent<{ newElement: unknown }>).detail
    if (newElement instanceof Element && keepsArtThroughMorph(this.element, newElement)) event.preventDefault()
  }

  private readonly redrawMorphedArt = (event: Event): void => {
    if (event.target !== this.element) return
    this.stop()
    this.start()
  }

  private start(): void {
    this.abort = new AbortController()
    this.drawn = undefined
    this.approach = "far"
    this.forgetCachedArtState()
    if (this.fluidValue) this.watchResizes()
    if (typeof IntersectionObserver === "undefined") {
      this.element.setAttribute("data-near", "")
      this.draw()
      return
    }
    this.observer = new IntersectionObserver(
      (entries) => {
        const near = nearNow(entries)
        if (near !== undefined) this.sighted(near)
      },
      { rootMargin: NEAR_VIEWPORT },
    )
    this.observer.observe(this.element)
  }

  // A page restored from the Turbo cache keeps the art state but not the canvas pixels.
  private forgetCachedArtState(): void {
    delete this.element.dataset.art
  }

  private drift(): void {
    this.stopDrifting?.()
    const card = this.element.closest<HTMLElement>(".card") ?? this.element
    this.stopDrifting = attachDrift(card, (lean) => this.leanTo(lean))
  }

  private stop(): void {
    this.stopDrifting?.()
    this.stopDrifting = undefined
    this.stopWatching()
    this.stopWatchingResizes()
    this.abort?.abort()
  }

  private sighted(near: boolean): void {
    this.element.toggleAttribute("data-near", near)
    const step = sighted(this.approach, near)
    this.approach = step.approach
    if (step.act === "draw") this.draw()
    if (step.act === "give-up") this.giveUpDraw()
  }

  private draw(): void {
    if (!this.abort) return
    const size = this.artSize()
    const signal = this.abort.signal
    this.drawn = size
    this.fetchingBack = false
    void drawCardArt(this.element, this.canvasTarget, this.urlValue, {
      ...size,
      ...this.palette(),
      depths: this.depthsValue,
      signal,
    }).then(() => {
      if (!signal.aborted) this.settled()
    })
  }

  private palette(): { paletteWidth: number; paletteHeight: number } {
    return {
      paletteWidth: this.paletteWidthValue || this.widthValue,
      paletteHeight: this.paletteHeightValue || this.heightValue,
    }
  }

  private settled(): void {
    if (this.driftsValue) this.drift()
    this.approach = drawSettled(this.approach)
    if (this.approach === "settled") this.stopWatching()
  }

  private giveUpDraw(): void {
    this.abort?.abort()
    this.abort = new AbortController()
    this.drawn = undefined
  }

  private redrawAtNewSize(): void {
    if (!this.drawn || !this.hasLayout()) return
    if (sameArtSize(this.drawn, this.artSize())) return
    this.abort?.abort()
    this.abort = new AbortController()
    this.draw()
  }

  private artSize(): ArtSize {
    const served = { width: this.widthValue, height: this.heightValue }
    if (!this.fluidValue) return served
    return artPixels(this.element.clientWidth, this.element.clientHeight, served, this.legibleValue)
  }

  private hasLayout(): boolean {
    return this.element.clientWidth > 0 && this.element.clientHeight > 0
  }

  private watchResizes(): void {
    if (typeof ResizeObserver === "undefined") return
    const resize = settle(() => this.redrawAtNewSize(), RESIZE_SETTLE_MS)
    this.resize = resize
    this.resizeObserver = new ResizeObserver(() => {
      if (this.drawn) resize.schedule()
    })
    this.resizeObserver.observe(this.element)
  }

  private stopWatching(): void {
    this.observer?.disconnect()
    this.observer = undefined
  }

  private stopWatchingResizes(): void {
    this.resizeObserver?.disconnect()
    this.resizeObserver = undefined
    this.resize?.cancel()
    this.resize = undefined
  }
}
