import { cropRegion } from "pixelcrush"
import { DEFAULT_ANCHOR, type DrawContext, type Surface } from "./downscale"

export type Lean = Readonly<{ dx: number; dy: number }>

export const LEVEL: Lean = { dx: 0, dy: 0 }

export const PLANE_ART = { width: 109, height: 112 } as const
export const PLANE_MARGIN = 8

export const DEEPEST = 7

export const PLANE_TRAVEL = 12.8

export const OUTLINE_SCALE = 4

const PLANE = { width: PLANE_ART.width + 2 * PLANE_MARGIN, height: PLANE_ART.height + 2 * PLANE_MARGIN }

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

type SpriteContext = DrawContext & Pick<CanvasRenderingContext2D, "globalCompositeOperation">

export type SpriteSize = { width: number; height: number; zoom: number }

// The image holds the outline of every plane, OUTLINE_SCALE times finer than its pixels, above the colours of those pixels.
export function planeSprite<S extends Surface<SpriteContext>>(
  image: CanvasImageSource,
  count: number,
  { width, height, zoom }: SpriteSize,
  createSurface: (width: number, height: number) => S | null,
): S | null {
  const cells = planeCells(width, height)
  const colors = createSurface(cells.width * count, cells.height)
  const cut = createSurface(cells.width * zoom * count, cells.height * zoom)
  if (!colors || !cut) return null
  copyPlanes(image, count, colors.context, { cells, from: 1, top: PLANE.height * OUTLINE_SCALE, to: 1 })
  copyPlanes(image, count, cut.context, { cells, from: OUTLINE_SCALE, top: 0, to: zoom })
  cut.context.globalCompositeOperation = "source-atop"
  cut.context.imageSmoothingEnabled = false
  const { width: across, height: down } = { width: cells.width * count, height: cells.height }
  cut.context.drawImage(colors.canvas, 0, 0, across, down, 0, 0, across * zoom, down * zoom)
  return cut
}

function copyPlanes(
  image: CanvasImageSource,
  count: number,
  context: DrawContext,
  { cells, from, top, to }: { cells: PlaneCells; from: number; top: number; to: number },
): void {
  const { x, y, width, height } = cells.source
  context.imageSmoothingEnabled = cells.scale * to !== from
  context.imageSmoothingQuality = "high"
  for (let index = 0; index < count; index++) {
    context.drawImage(
      image,
      (index * PLANE.width + x) * from,
      top + y * from,
      width * from,
      height * from,
      index * cells.width * to,
      0,
      cells.width * to,
      cells.height * to,
    )
  }
}

export function planeShift(
  depth: number,
  lean: number,
  { scale, margin }: Pick<PlaneCells, "scale" | "margin">,
): number {
  const shift = (depth / DEEPEST) * PLANE_TRAVEL * lean * scale
  return Math.min(margin, Math.max(-margin, shift))
}

export type PlaneView = { width: number; height: number; lean?: Lean; zoom?: number }

export function planePlaces(
  depths: readonly number[],
  { width, height, lean = LEVEL, zoom = 1 }: PlaneView,
): { x: number; y: number }[] {
  const cells = planeCells(width, height)
  const place = (depth: number, along: number) => Math.round((planeShift(depth, along, cells) - cells.margin) * zoom)
  return depths.map((depth) => ({ x: place(depth, lean.dx), y: place(depth, lean.dy) }))
}

export function drawPlanes(
  context: Pick<CanvasRenderingContext2D, "clearRect" | "drawImage" | "imageSmoothingEnabled">,
  sprite: CanvasImageSource,
  depths: readonly number[],
  view: PlaneView,
): void {
  const { width, height, zoom = 1 } = view
  const cells = planeCells(width, height)
  context.imageSmoothingEnabled = false
  context.clearRect(0, 0, width * zoom, height * zoom)
  planePlaces(depths, view).forEach(({ x, y }, index) => {
    context.drawImage(
      sprite,
      index * cells.width * zoom,
      0,
      cells.width * zoom,
      cells.height * zoom,
      x,
      y,
      cells.width * zoom,
      cells.height * zoom,
    )
  })
}
