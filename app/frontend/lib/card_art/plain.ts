import { downscale, type Surface } from "./downscale"
import { abortable, abortError, ArtMissingError, isAbortError } from "./errors"
import { isTooSmall } from "./placeholder"
import { drawPlanes, planeSprite, type SpriteSize } from "./planes"

export type PlainOptions = { width: number; height: number; planes?: number; zoom?: number; signal?: AbortSignal }

export type PlainRenderer = (url: string, canvas: HTMLCanvasElement, options: PlainOptions) => Promise<void>

export const renderPlain: PlainRenderer = async (url, canvas, { width, height, planes = 0, zoom = 1, signal }) => {
  if (signal?.aborted) throw abortError()
  const image = new Image()
  image.referrerPolicy = "no-referrer"
  image.src = url
  try {
    await abortable(image.decode(), signal)
  } catch (error) {
    if (isAbortError(error)) throw error
    throw new ArtMissingError(url)
  }
  if (planes > 0) return drawLevelPlanes(image, canvas, planes, { width, height, zoom })
  if (isTooSmall(image.naturalWidth, image.naturalHeight)) throw new ArtMissingError(url)

  const last = downscale(image, image.naturalWidth, image.naturalHeight, width, height, scratch)
  if (!last) throw new Error("No 2D context on a scratch canvas")
  if (signal?.aborted) throw abortError()

  const context = canvas.getContext("2d")
  if (!context) throw new Error("No 2D context on the target canvas")
  canvas.width = width
  canvas.height = height
  context.imageSmoothingEnabled = true
  context.imageSmoothingQuality = "high"
  context.drawImage(last.canvas, 0, 0, last.width, last.height, 0, 0, width, height)
}

function drawLevelPlanes(image: HTMLImageElement, canvas: HTMLCanvasElement, planes: number, size: SpriteSize): void {
  const sprite = planeSprite(image, planes, size, scratch)
  const context = canvas.getContext("2d")
  if (!sprite || !context) throw new Error("No 2D context for the planes")
  canvas.width = size.width * size.zoom
  canvas.height = size.height * size.zoom
  drawPlanes(context, sprite.canvas, Array<number>(planes).fill(0), size)
}

function scratch(width: number, height: number): Surface<CanvasRenderingContext2D> | null {
  const canvas = document.createElement("canvas")
  canvas.width = width
  canvas.height = height
  const context = canvas.getContext("2d")
  return context ? { canvas, context } : null
}
