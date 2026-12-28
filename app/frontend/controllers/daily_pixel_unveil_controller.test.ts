import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import finished from "../../../test/frontend_fixtures/daily_pixel_screen_finished.html?raw"
import { LIFT_MS, SETTLE_MS, STEP_MS, VICTORY_HOLD_MS } from "../lib/daily_pixel_unveil"
import { mount, stopMounted } from "../test/mount"
import DailyPixelUnveilController from "./daily_pixel_unveil_controller"

const FULL = 336
const controllers = { "daily-pixel-unveil": DailyPixelUnveilController }
const reveal = () => document.querySelector<HTMLElement>(".daily-pixel__reveal")!
const canvas = () => document.querySelector<HTMLCanvasElement>(".daily-pixel__unveil")!
const cardArt = () => document.querySelector<HTMLElement>(".card__art")!
const stage = () => document.querySelector<HTMLElement>(".daily-pixel__stage")!
const victory = () => document.querySelector<HTMLElement>(".daily-pixel__victory")!

describe("the unveil of a finished game", () => {
  const draws: number[][] = []

  beforeEach(() => {
    vi.useFakeTimers()
    draws.length = 0
    vi.spyOn(HTMLCanvasElement.prototype, "getContext").mockReturnValue({
      imageSmoothingEnabled: true,
      drawImage: (_source: unknown, ...rest: number[]) => draws.push(rest),
    } as unknown as CanvasRenderingContext2D)
    vi.spyOn(HTMLImageElement.prototype, "complete", "get").mockReturnValue(true)
    vi.spyOn(HTMLImageElement.prototype, "naturalWidth", "get").mockReturnValue(460)
    vi.spyOn(HTMLImageElement.prototype, "naturalHeight", "get").mockReturnValue(215)
  })

  afterEach(() => {
    stopMounted()
    vi.restoreAllMocks()
    vi.useRealTimers()
  })

  const unveiled = finished.replace(/(data-daily-pixel-unveil-animate-value=")false"/, '$1true"')

  it("leaves the card alone when the game was not just finished", async () => {
    await mount(finished, controllers)
    await vi.advanceTimersByTimeAsync(5000)

    expect(draws).toHaveLength(0)
    expect(reveal().classList.contains("is-unveiling")).toBe(false)
  })

  it("steps through the pixel sizes, then lands on the art of the card and hides the victory", async () => {
    vi.spyOn(HTMLElement.prototype, "getBoundingClientRect").mockImplementation(function (this: HTMLElement) {
      return this === cardArt() ? new DOMRect(40, 90, 218, 224) : new DOMRect(0, 0, 760, 800)
    })
    await mount(unveiled, controllers)
    cardArt().dataset.art = "drawn"

    expect(reveal().classList.contains("is-unveiling")).toBe(true)
    expect(victory().hidden).toBe(true)

    expect(stage().classList.contains("is-lifted")).toBe(true)

    const sizes = JSON.parse(reveal().dataset.dailyPixelUnveilSizesValue!) as number[]
    await vi.advanceTimersByTimeAsync(LIFT_MS + STEP_MS * sizes.length)
    expect(draws.filter((draw) => draw.length === 8 && draw[6] !== FULL).map((draw) => draw[6])).toEqual(sizes)
    expect([canvas().width, canvas().height]).toEqual([109, 112])
    expect(victory().hidden).toBe(false)

    await vi.advanceTimersByTimeAsync(SETTLE_MS + VICTORY_HOLD_MS)
    expect(reveal().classList.contains("is-returning")).toBe(true)
    expect(stage().classList.contains("is-lifted")).toBe(true)
    const { left, top, width, height } = stage().style
    expect([left, top, width, height]).toEqual(["40px", "90px", "218px", "224px"])

    await vi.advanceTimersByTimeAsync(LIFT_MS)
    expect(stage().classList.contains("is-lifted")).toBe(false)
    expect(reveal().classList.contains("is-unveiling")).toBe(false)
    expect(victory().hidden).toBe(true)
  })

  it("keeps the unveil in place on a phone", async () => {
    vi.spyOn(window, "matchMedia").mockImplementation(
      (query) => ({ matches: query.includes("719px"), media: query }) as MediaQueryList,
    )
    await mount(unveiled, controllers)

    expect(reveal().classList.contains("is-unveiling")).toBe(true)
    expect(stage().classList.contains("is-lifted")).toBe(false)
    await vi.advanceTimersByTimeAsync(10000)
    expect(reveal().classList.contains("is-unveiling")).toBe(false)
  })
})
