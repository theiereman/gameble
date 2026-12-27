import { describe, expect, it, vi } from "vitest"
import { drawPlanes, planeCells, planeShift, planeSprite } from "./planes"
import { FakeBitmap, FakeSurface } from "./test_fakes"
import { image, type Rgba } from "./test_helpers"

const FULL = { width: 109, height: 112 }

const strip = (planes: number, colorAt: (x: number, y: number) => Rgba) =>
  new FakeBitmap(image(125 * planes, 128, colorAt)) as unknown as CanvasImageSource

function sprite(count: number, source: CanvasImageSource, { width, height } = FULL) {
  const made = planeSprite(source, count, width, height, (across, down) => {
    return new FakeSurface(across, down) as unknown as { canvas: CanvasImageSource; context: CanvasRenderingContext2D }
  })
  return made as unknown as FakeSurface
}

describe("planeCells", () => {
  it("takes each plane as it is, its margin included, at the full art size", () => {
    expect(planeCells(109, 112)).toEqual({
      width: 125,
      height: 128,
      margin: 8,
      scale: 1,
      source: { x: 0, y: 0, width: 125, height: 128 },
    })
  })

  it.each([
    [94, 97],
    [72, 74],
    [50, 51],
    [22, 30],
    [88, 84],
  ])("stays inside its plane at %i × %i, without stretching the art", (width, height) => {
    const { source, width: across, height: down } = planeCells(width, height)
    expect(source.x).toBeGreaterThanOrEqual(0)
    expect(source.y).toBeGreaterThanOrEqual(0)
    expect(source.x + source.width).toBeLessThanOrEqual(125)
    expect(source.y + source.height).toBeLessThanOrEqual(128)
    expect(source.width / across).toBeCloseTo(source.height / down)
  })
})

describe("planeShift", () => {
  it("moves near and far planes apart, never past the margin", () => {
    const cells = planeCells(109, 112)
    expect(planeShift(7, 0.5, cells)).toBeCloseTo(6.4)
    expect(planeShift(-7, 0.5, cells)).toBeCloseTo(-6.4)
    expect(planeShift(0, 0.5, cells)).toBe(0)
    expect(planeShift(7, 5, cells)).toBe(8)
  })
})

describe("planeSprite", () => {
  it("keeps full-size planes pixel for pixel, and leaves no half-clear pixel", () => {
    const source = strip(2, (x, y) => [x % 250, y, 7, x < 125 ? 255 : x % 2 ? 127 : 128])
    const { pixels } = sprite(2, source)

    expect([pixels.width, pixels.height]).toEqual([250, 128])
    expect([...pixels.data.subarray(0, 8)]).toEqual([0, 0, 7, 255, 1, 0, 7, 255])
    const second = [...pixels.data.subarray(125 * 4, 127 * 4)]
    expect([second[3], second[7]]).toEqual([0, 255])
  })
})

describe("drawPlanes", () => {
  it("draws from the farthest to the nearest, each shifted by its depth", () => {
    const drawImage = vi.fn()
    const context = { drawImage, clearRect: vi.fn(), imageSmoothingEnabled: true }
    const source = {} as CanvasImageSource

    drawPlanes(context, source, [-7, 0, 7], { ...FULL, lean: { dx: 0.5, dy: -0.5 }, zoom: 4 })

    expect(context.imageSmoothingEnabled).toBe(false)
    expect(context.clearRect).toHaveBeenCalledWith(0, 0, 436, 448)
    expect(drawImage.mock.calls).toEqual([
      [source, 0, 0, 125, 128, -58, -6, 500, 512],
      [source, 125, 0, 125, 128, -32, -32, 500, 512],
      [source, 250, 0, 125, 128, -6, -58, 500, 512],
    ])
  })
})
