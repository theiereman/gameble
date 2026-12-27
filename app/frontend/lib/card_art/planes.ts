import { cropRegion } from "pixelcrush"
import { DEFAULT_ANCHOR, type DrawContext, type Surface } from "./downscale"

export type Lean = Readonly<{ dx: number; dy: number }>

export const LEVEL: Lean = { dx: 0, dy: 0 }

export const PLANE_ART = { width: 109, height: 112 } as const
export const PLANE_MARGIN = 8

export const DEEPEST = 7

export const PLANE_TRAVEL = 12.8

const PLANE_WIDTH = PLANE_ART.width + 2 * PLANE_MARGIN
const OPAQUE_FROM = 128

type Region = { x: number; y: number; width: number; height: number }

export type PlaneCells = { width: number; height: number; margin: number; scale: number; source: Region }

export function planeCells(width: number, height: number): PlaneCells {
  const crop = cropRegion(PLANE_ART.width, PLANE_ART.height, { width, height, anchor: { y: DEFAULT_ANCHOR } })
  const scale = width / crop.width
  const margin = Math.floor(PLANE_MARGIN * Math.min(scale, height / crop.height))
  const spare = margin / scale
  return {
    width: width + 2 * margin,
    height: height + 2 * margin,
    margin,
    scale,
    source: {
      x: PLANE_MARGIN + crop.x - spare,
      y: PLANE_MARGIN + crop.y - spare,
      width: crop.width + 2 * spare,
      height: crop.height + 2 * spare,
    },
  }
}

type SpriteContext = DrawContext & Pick<CanvasRenderingContext2D, "getImageData" | "putImageData">

export function planeSprite<S extends Surface<SpriteContext>>(
  image: CanvasImageSource,
  count: number,
  width: number,
  height: number,
  createSurface: (width: number, height: number) => S | null,
): S | null {
  const cells = planeCells(width, height)
  const surface = createSurface(cells.width * count, cells.height)
  if (!surface) return null
  const { context } = surface
  context.imageSmoothingEnabled = cells.scale !== 1
  context.imageSmoothingQuality = "high"
  for (let index = 0; index < count; index++) {
    const { x, y, width: across, height: down } = cells.source
    context.drawImage(
      image,
      index * PLANE_WIDTH + x,
      y,
      across,
      down,
      index * cells.width,
      0,
      cells.width,
      cells.height,
    )
  }
  const pixels = context.getImageData(0, 0, cells.width * count, cells.height)
  for (let offset = 3; offset < pixels.data.length; offset += 4) {
    pixels.data[offset] = pixels.data[offset] < OPAQUE_FROM ? 0 : 255
  }
  context.putImageData(pixels, 0, 0)
  return surface
}

export function planeShift(
  depth: number,
  lean: number,
  { scale, margin }: Pick<PlaneCells, "scale" | "margin">,
): number {
  const shift = (depth / DEEPEST) * PLANE_TRAVEL * lean * scale
  return Math.min(margin, Math.max(-margin, shift))
}

export function drawPlanes(
  context: Pick<CanvasRenderingContext2D, "clearRect" | "drawImage" | "imageSmoothingEnabled">,
  sprite: CanvasImageSource,
  depths: readonly number[],
  { width, height, lean = LEVEL, zoom = 1 }: { width: number; height: number; lean?: Lean; zoom?: number },
): void {
  const cells = planeCells(width, height)
  const place = (depth: number, along: number) => Math.round((planeShift(depth, along, cells) - cells.margin) * zoom)
  context.imageSmoothingEnabled = false
  context.clearRect(0, 0, width * zoom, height * zoom)
  depths.forEach((depth, index) => {
    context.drawImage(
      sprite,
      index * cells.width,
      0,
      cells.width,
      cells.height,
      place(depth, lean.dx),
      place(depth, lean.dy),
      cells.width * zoom,
      cells.height * zoom,
    )
  })
}
