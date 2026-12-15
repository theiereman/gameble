import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import finished from "../../../test/frontend_fixtures/daily_pixel_screen_finished.html?raw"
import { LIFT_MS, SETTLE_MS, STEP_MS, VICTORY_HOLD_MS } from "../lib/daily_pixel_unveil"
import { mount, stopMounted } from "../test/mount"
import DailyPixelUnveilController from "./daily_pixel_unveil_controller"

const FULL = 336
const controllers = { "daily-pixel-unveil": DailyPixelUnveilController }
const picture = () => document.querySelector<HTMLElement>(".daily-pixel__picture")!
const canvas = () => document.querySelector<HTMLCanvasElement>("canvas")!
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

  it("leaves a picture alone when the game was not just finished", async () => {
    await mount(finished, controllers)
    await vi.advanceTimersByTimeAsync(5000)

    expect(draws).toHaveLength(0)
    expect(picture().classList.contains("is-unveiling")).toBe(false)
    expect(canvas().hidden).toBe(true)
  })

  it("steps through the pixel sizes, then settles on the cover and hides the victory", async () => {
    await mount(unveiled, controllers)

    expect(picture().classList.contains("is-unveiling")).toBe(true)
    expect(canvas().hidden).toBe(false)
    expect(victory().hidden).toBe(true)

    expect(stage().classList.contains("is-lifted")).toBe(true)

    const sizes = JSON.parse(picture().dataset.dailyPixelUnveilSizesValue!) as number[]
    await vi.advanceTimersByTimeAsync(LIFT_MS + STEP_MS * sizes.length)
    expect(draws.filter((draw) => draw[6] !== FULL).map((draw) => draw[6])).toEqual(sizes)
    expect(picture().classList.contains("is-settling")).toBe(true)
    expect(victory().hidden).toBe(false)

    await vi.advanceTimersByTimeAsync(SETTLE_MS + VICTORY_HOLD_MS)
    expect(picture().classList.contains("is-returning")).toBe(true)
    expect(stage().classList.contains("is-lifted")).toBe(true)

    await vi.advanceTimersByTimeAsync(LIFT_MS)
    expect(stage().classList.contains("is-lifted")).toBe(false)
    expect(picture().classList.contains("is-unveiling")).toBe(false)
    expect(canvas().hidden).toBe(true)
    expect(victory().hidden).toBe(true)
  })

  it("keeps the cover in place on a phone", async () => {
    vi.spyOn(window, "matchMedia").mockImplementation(
      (query) => ({ matches: query.includes("719px"), media: query }) as MediaQueryList,
    )
    await mount(unveiled, controllers)

    expect(picture().classList.contains("is-unveiling")).toBe(true)
    expect(stage().classList.contains("is-lifted")).toBe(false)
    await vi.advanceTimersByTimeAsync(10000)
    expect(picture().classList.contains("is-unveiling")).toBe(false)
  })
})
