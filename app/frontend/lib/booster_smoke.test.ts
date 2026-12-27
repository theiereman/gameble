// @vitest-environment happy-dom
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import { SmokeBreath } from "./booster_smoke"

const DELAY = 144

describe("SmokeBreath", () => {
  let now = 0
  let waiting: FrameRequestCallback[] = []
  let stamps = 0

  const run = (ms: number) => {
    const end = now + ms
    while (now < end) {
      now += 16
      waiting.splice(0).forEach((frame) => frame(now))
    }
  }

  function stage() {
    const canvas = document.createElement("canvas")
    const context = { canvas, clearRect: () => {}, drawImage: () => stamps++ }
    canvas.getContext = (() => context) as unknown as HTMLCanvasElement["getContext"]
    canvas.getBoundingClientRect = () => new DOMRect(0, 0, 400, 300)
    return { canvas, smoke: new SmokeBreath(() => canvas) }
  }

  beforeEach(() => {
    now = 0
    waiting = []
    stamps = 0
    vi.spyOn(performance, "now").mockImplementation(() => now)
    vi.stubGlobal("requestAnimationFrame", (frame: FrameRequestCallback) => waiting.push(frame))
    vi.stubGlobal("cancelAnimationFrame", () => (waiting = []))
    vi.stubGlobal(
      "Image",
      class {
        src = ""
        complete = true
        naturalWidth = 1
      },
    )
  })

  afterEach(() => {
    vi.restoreAllMocks()
    vi.unstubAllGlobals()
  })

  it("waits for its moment, rises at half the stage's pixels, then stops by itself", () => {
    const { canvas, smoke } = stage()

    smoke.breathe({ x: 200, y: 150 }, DELAY)
    run(DELAY - 16)
    expect(stamps).toBe(0)
    expect([canvas.width, canvas.height]).toEqual([200, 150])

    run(100)
    expect(stamps).toBeGreaterThan(0)

    run(700)
    expect(waiting).toEqual([])
  })

  it("leaves nothing to draw once cleared", () => {
    const { smoke } = stage()
    smoke.breathe({ x: 200, y: 150 }, 0)

    smoke.clear()
    run(300)

    expect(stamps).toBe(0)
  })

  it("does without a stage", () => {
    expect(() => new SmokeBreath(() => null).breathe({ x: 0, y: 0 }, 0)).not.toThrow()
  })
})
