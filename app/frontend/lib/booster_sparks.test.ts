// @vitest-environment happy-dom
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import { Sparks } from "./booster_sparks"

const FLOOR = 300 - 14
const EMBER_MIDDLE = 8
const LONGEST_LIFE = 2400

describe("Sparks", () => {
  let now = 0
  let waiting: FrameRequestCallback[] = []
  let embers: Array<{ x: number; y: number }> = []

  const run = (ms: number) => {
    const end = now + ms
    while (now < end) {
      now += 16
      waiting.splice(0).forEach((frame) => frame(now))
    }
  }

  function stage(): Sparks {
    const canvas = document.createElement("canvas")
    canvas.width = 400
    canvas.height = 300
    const context = {
      clearRect: () => (embers = []),
      fillRect: () => {},
      drawImage: (...values: number[]) => embers.push({ x: values[5] + EMBER_MIDDLE, y: values[6] + EMBER_MIDDLE }),
    }
    canvas.getContext = (() => context) as unknown as HTMLCanvasElement["getContext"]
    document.body.append(canvas)
    return new Sparks(() => canvas)
  }

  beforeEach(() => {
    now = 0
    waiting = []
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
    document.body.replaceChildren()
  })

  it("throws every ember of the burst, bounces them on the stage's floor, then stops by itself", () => {
    const sparks = stage()
    sparks.burst({ x: 200, y: 150 }, 40)

    run(16)
    expect(embers).toHaveLength(40)

    run(1000)
    expect(Math.max(...embers.map(({ y }) => y))).toBeLessThanOrEqual(FLOOR + 1)

    run(LONGEST_LIFE)
    expect(waiting).toEqual([])
  })
})
