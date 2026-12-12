// @vitest-environment happy-dom
import { beforeEach, describe, expect, it, vi } from "vitest"
import { fakeCanvas } from "../test/fake_canvas"
import { useFakeTimers } from "../test/fake_timers"
import { particlesOn, type Burst } from "./duel_lanes_particles"

const burst: Burst = { count: 5, colours: ["--color-gold"], speed: [100, 200], life: [0.3, 0.5] }

let context: ReturnType<typeof fakeCanvas>
let canvas: HTMLCanvasElement

beforeEach(() => {
  vi.restoreAllMocks()
  useFakeTimers()
  context = fakeCanvas()
  canvas = document.createElement("canvas")
  canvas.hidden = true
  document.body.replaceChildren(canvas)
})

describe("the particles of a canvas", () => {
  it("draws two bursts with one loop, then stops and hides the canvas", async () => {
    const frames = vi.spyOn(window, "requestAnimationFrame")
    const particles = particlesOn(canvas)

    particles.burst({ x: 10, y: 10 }, burst)
    particles.burst({ x: 20, y: 20 }, burst)
    expect(frames).toHaveBeenCalledTimes(1)
    expect(canvas.hidden).toBe(false)

    await vi.advanceTimersByTimeAsync(100)
    expect(context.fillRect.mock.calls.length).toBeGreaterThan(10)

    await vi.advanceTimersByTimeAsync(1000)
    expect(canvas.hidden).toBe(true)
    expect(vi.getTimerCount()).toBe(0)
  })

  it("drops every particle and its loop when cleared", async () => {
    const particles = particlesOn(canvas)
    particles.burst({ x: 0, y: 0 }, burst)

    particles.clear()

    expect(canvas.hidden).toBe(true)
    expect(vi.getTimerCount()).toBe(0)
  })
})
