import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import legendaryCard from "../../../test/frontend_fixtures/legendary_card.html?raw"
import { mount } from "../test/mount"
import { intersect } from "../test/polyfills"
import CardArtController from "./card_art_controller"
import TiltController from "./tilt_controller"

const art = () => document.querySelector<HTMLElement>(".card__art")!
const canvas = () => art().querySelector("canvas")!
const depths = () => JSON.parse(art().dataset.cardArtDepthsValue!) as number[]
const lean = (dx: number, dy: number) =>
  art().dispatchEvent(new CustomEvent("tilt:lean", { detail: { dx, dy }, bubbles: false }))

let answered: Promise<void>
const context = { clearRect: vi.fn(), drawImage: vi.fn(), imageSmoothingEnabled: true }

class DrawingWorker extends EventTarget {
  postMessage({ id }: { id: number }): void {
    answered = Promise.resolve().then(() => {
      const bitmap = { close: () => {} }
      this.dispatchEvent(new MessageEvent("message", { data: { id, status: "drawn", bitmap } }))
    })
  }

  terminate(): void {}
}

describe("a legendary card's planes", () => {
  beforeEach(async () => {
    vi.stubGlobal("Worker", DrawingWorker)
    vi.stubGlobal("OffscreenCanvas", class {})
    vi.stubGlobal("createImageBitmap", () => {})
    vi.spyOn(HTMLCanvasElement.prototype, "getContext").mockReturnValue(context as never)
    await mount(legendaryCard, { tilt: TiltController, "card-art": CardArtController })
  })

  afterEach(() => {
    context.drawImage.mockClear()
  })

  async function draw(): Promise<void> {
    intersect(art(), true)
    await answered
    await vi.waitFor(() => expect(art().dataset.art).toBe("drawn"))
    context.drawImage.mockClear()
  }

  it("lean finely while the card moves, and go back to the art's own size once it is level", async () => {
    await draw()

    lean(0.5, 0)
    expect([canvas().width, canvas().height]).toEqual([218, 224])
    const lefts = context.drawImage.mock.calls.map((call) => call[5] as number)
    expect(lefts).toHaveLength(depths().length)
    expect(lefts).toEqual([...lefts].sort((a, b) => a - b))
    expect(lefts.at(-1)).toBeGreaterThan(lefts[0]!)

    lean(0, 0)
    expect([canvas().width, canvas().height]).toEqual([109, 112])
  })

  it("follow the pointer over the card", async () => {
    await draw()
    const card = document.querySelector(".card")!

    card.dispatchEvent(new PointerEvent("pointermove", { pointerId: 1, pointerType: "mouse", clientX: 9, clientY: 9 }))

    await vi.waitFor(() => expect(context.drawImage).toHaveBeenCalled())
  })

  it("stay still until the art is drawn", () => {
    lean(0.5, 0.5)
    expect(context.drawImage).not.toHaveBeenCalled()
  })
})
