// @vitest-environment happy-dom
import { afterEach, describe, expect, it, vi } from "vitest"
import { loseImage } from "./duel_arena_image_loss"
import { PixelLayer } from "./duel_arena_pixels"
import { serverTemplate } from "./server_html"

const sized = (element: Element, width: number, height: number): void => {
  element.getBoundingClientRect = () => new DOMRect(0, 0, width, height)
}

const boardWithSlot = (width: number, height: number): HTMLElement => {
  const markup = `
    <div class="arena"><div class="arena-slot">
      <span class="arena-card"><canvas class="arena-card__canvas" width="80" height="66"></canvas></span>
    </div></div>
    <span class="arena-tube"><span class="arena-tube__reel"><i class="arena-tube__bar"></i><b class="arena-tube__lines"></b></span><canvas class="arena-tube__snow"></canvas></span>`
  document.body.replaceChildren(serverTemplate(markup).content)
  const arena = document.querySelector<HTMLElement>(".arena")!
  sized(arena, 844, 390)
  sized(arena.querySelector(".arena-slot")!, width, height)
  return arena
}

const layerOver = (arena: HTMLElement): PixelLayer => {
  const layer = new PixelLayer(arena, null)
  layer.centre(arena)
  return layer
}

afterEach(() => vi.restoreAllMocks())

describe("the effects' slot", () => {
  it.each([
    { board: "a desktop's", width: 172, height: 258, tall: 129 },
    { board: "a shrunk desktop's", width: 86, height: 129, tall: 129 },
    { board: "a phone's", width: 86, height: 100, tall: 100 },
  ])("is as tall as $board", ({ width, height, tall }) => {
    expect(layerOver(boardWithSlot(width, height)).slot).toEqual({ width: 86, height: tall })
  })
})

describe("a card losing its image", () => {
  it("keeps its cover under the snow", () => {
    const context = {
      drawImage: vi.fn(),
      putImageData: vi.fn(),
      createImageData: (width: number, height: number) => ({ data: new Uint8ClampedArray(width * height * 4) }),
    }
    vi.spyOn(HTMLCanvasElement.prototype, "getContext").mockReturnValue(context as never)
    const layer = layerOver(boardWithSlot(86, 100))
    const tube = document.querySelector<HTMLElement>(".arena-tube")!

    loseImage(document.querySelector<HTMLElement>(".arena-card")!, tube, layer, {
      towards: 1,
      ms: 300,
      slip: 12,
      force: 0.4,
    })
    layer.clear()

    const covers = [...tube.querySelectorAll<HTMLCanvasElement>(".arena-card__canvas")]
    const snow = tube.querySelector<HTMLCanvasElement>(".arena-tube__snow")!
    expect(covers.map(({ width, height }) => [width, height])).toEqual([
      [80, 66],
      [80, 66],
    ])
    expect([snow.width, snow.height]).toEqual([172, 200])
  })
})
