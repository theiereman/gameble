import { describe, expect, it, vi } from "vitest"
import { drawPlanes, planeCells, planeShift, planeSprite } from "./planes"

const FULL = { width: 109, height: 112 }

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
  it("cuts the enlarged pixels of each plane along its finer outline", () => {
    const image = {} as CanvasImageSource
    const surfaces: { canvas: CanvasImageSource; size: number[]; steps: unknown[][] }[] = []
    const sprite = planeSprite(image, 2, { ...FULL, zoom: 2 }, (across, down) => {
      const canvas = {} as CanvasImageSource
      const steps: unknown[][] = []
      const context = {
        globalCompositeOperation: "source-over",
        imageSmoothingEnabled: false,
        drawImage(...args: unknown[]) {
          steps.push([this.globalCompositeOperation, this.imageSmoothingEnabled, ...args])
        },
      }
      surfaces.push({ canvas, size: [across, down], steps })
      return { canvas, context: context as unknown as CanvasRenderingContext2D }
    })

    const [colors, cut] = surfaces
    expect(sprite?.canvas).toBe(cut.canvas)
    expect([colors.size, cut.size]).toEqual([
      [250, 128],
      [500, 256],
    ])
    expect(colors.steps).toEqual([
      ["source-over", false, image, 0, 512, 125, 128, 0, 0, 125, 128],
      ["source-over", false, image, 125, 512, 125, 128, 125, 0, 125, 128],
    ])
    expect(cut.steps).toEqual([
      ["source-over", true, image, 0, 0, 500, 512, 0, 0, 250, 256],
      ["source-over", true, image, 500, 0, 500, 512, 250, 0, 250, 256],
      ["source-atop", false, colors.canvas, 0, 0, 250, 128, 0, 0, 500, 256],
    ])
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
      [source, 0, 0, 500, 512, -58, -6, 500, 512],
      [source, 500, 0, 500, 512, -32, -32, 500, 512],
      [source, 1000, 0, 500, 512, -6, -58, 500, 512],
    ])
  })
})
