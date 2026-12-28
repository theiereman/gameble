import { applyPalette, buildPalette, pixelate, type Color, type Pixels } from "pixelcrush"
import { downscale } from "./downscale"
import { findSharpBand, SAMPLE_WIDTH, type Band } from "./letterbox"
import { isFlatGrey, isTooSmall } from "./placeholder"
import { planeSprite } from "./planes"

export type ArtJob = {
  url: string
  width: number
  height: number
  paletteWidth: number
  paletteHeight: number
  colors: number
  planes?: number
  zoom?: number
}

export type JobResult =
  { status: "drawn"; bitmap: ImageBitmap } | { status: "missing" } | { status: "cors" } | { status: "unsupported" }

export type JobRequest = ArtJob & { id: number }
export type JobResponse = JobResult & { id: number }

export const IMAGE_REQUEST: Readonly<RequestInit> = Object.freeze({
  mode: "cors",
  credentials: "omit",
  referrerPolicy: "no-referrer",
})

export const FETCH_TIMEOUT_MS = 20_000

export const PALETTE_LIMIT = 256

export type WorkerContext = Pick<
  OffscreenCanvasRenderingContext2D,
  | "drawImage"
  | "globalCompositeOperation"
  | "imageSmoothingEnabled"
  | "imageSmoothingQuality"
  | "getImageData"
  | "putImageData"
>

export type WorkerSurface = {
  canvas: CanvasImageSource & { transferToImageBitmap(): ImageBitmap }
  context: WorkerContext
}

export type JobEnvironment = {
  fetch: (url: string, init: RequestInit) => Promise<Pick<Response, "ok" | "blob">>
  createImageBitmap: (blob: Blob) => Promise<ImageBitmap>
  createSurface: (width: number, height: number) => WorkerSurface | null
  palettes: PaletteCache
  fetchTimeout?: number
}

export class PaletteCache {
  readonly limit: number
  #entries = new Map<string, { colors: number; palette: Color[] }>()

  constructor(limit = PALETTE_LIMIT) {
    this.limit = limit
  }

  get size(): number {
    return this.#entries.size
  }

  get(url: string, colors: number): Color[] | undefined {
    const entry = this.#entries.get(url)
    if (!entry || entry.colors !== colors) return undefined
    this.#entries.delete(url)
    this.#entries.set(url, entry)
    return entry.palette
  }

  set(url: string, colors: number, palette: Color[]): void {
    this.#entries.delete(url)
    this.#entries.set(url, { colors, palette })
    while (this.#entries.size > this.limit) this.#entries.delete(this.#entries.keys().next().value!)
  }
}

const MISSING: JobResult = { status: "missing" }
const UNSUPPORTED: JobResult = { status: "unsupported" }

export async function runJob(job: ArtJob, environment: JobEnvironment): Promise<JobResult> {
  const timeout = new AbortController()
  const timer = setTimeout(
    () => timeout.abort(new DOMException("The image request timed out", "TimeoutError")),
    environment.fetchTimeout ?? FETCH_TIMEOUT_MS,
  )
  let blob: Blob
  try {
    let response: Pick<Response, "ok" | "blob">
    try {
      response = await environment.fetch(job.url, { ...IMAGE_REQUEST, signal: timeout.signal })
    } catch {
      return timeout.signal.aborted ? MISSING : { status: "cors" }
    }
    if (!response.ok) return MISSING
    try {
      blob = await response.blob()
    } catch {
      return MISSING
    }
  } finally {
    clearTimeout(timer)
  }

  let bitmap: ImageBitmap
  try {
    bitmap = await environment.createImageBitmap(blob)
  } catch {
    return MISSING
  }

  try {
    if (job.planes) return planesOf(bitmap, job.planes, job, environment)
    if (isTooSmall(bitmap.width, bitmap.height)) return MISSING
    const band = sharpBand(bitmap, environment)
    const art = artPixels(bitmap, job.width, job.height, band, environment)
    if (!art) return UNSUPPORTED

    let palette = environment.palettes.get(job.url, job.colors)
    if (!palette) {
      const atPaletteSize =
        job.paletteWidth === job.width && job.paletteHeight === job.height
          ? art
          : artPixels(bitmap, job.paletteWidth, job.paletteHeight, band, environment)
      if (!atPaletteSize) return UNSUPPORTED
      if (isFlatGrey(atPaletteSize)) return MISSING
      palette = buildPalette(atPaletteSize, job.colors)
      environment.palettes.set(job.url, job.colors, palette)
    }

    const output = environment.createSurface(job.width, job.height)
    if (!output) return UNSUPPORTED
    const filtered = applyPalette(art, palette)
    // pixelcrush types the data as a Uint8ClampedArray on any buffer; applyPalette allocates a plain ArrayBuffer.
    const data = filtered.data as Uint8ClampedArray<ArrayBuffer>
    output.context.putImageData(new ImageData(data, filtered.width, filtered.height), 0, 0)
    return { status: "drawn", bitmap: output.canvas.transferToImageBitmap() }
  } catch {
    return MISSING
  } finally {
    bitmap.close()
  }
}

function planesOf(
  bitmap: ImageBitmap,
  count: number,
  { width, height, zoom = 1 }: ArtJob,
  { createSurface }: JobEnvironment,
): JobResult {
  const sprite = planeSprite(bitmap, count, { width, height, zoom }, createSurface)
  return sprite ? { status: "drawn", bitmap: sprite.canvas.transferToImageBitmap() } : UNSUPPORTED
}

function sharpBand(bitmap: ImageBitmap, { createSurface }: JobEnvironment): Band | null {
  const height = Math.round((SAMPLE_WIDTH * bitmap.height) / bitmap.width)
  if (height <= SAMPLE_WIDTH) return null
  const surface = createSurface(SAMPLE_WIDTH, height)
  if (!surface) return null
  surface.context.imageSmoothingEnabled = true
  surface.context.imageSmoothingQuality = "high"
  surface.context.drawImage(bitmap, 0, 0, bitmap.width, bitmap.height, 0, 0, SAMPLE_WIDTH, height)
  const { data } = surface.context.getImageData(0, 0, SAMPLE_WIDTH, height)
  return findSharpBand({ width: SAMPLE_WIDTH, height, data })
}

function artPixels(
  bitmap: ImageBitmap,
  width: number,
  height: number,
  band: Band | null,
  { createSurface }: JobEnvironment,
): Pixels | null {
  const last = downscale(bitmap, bitmap.width, bitmap.height, width, height, createSurface, undefined, band)
  if (!last) return null
  const { data } = last.context.getImageData(0, 0, last.width, last.height)
  return pixelate({ width: last.width, height: last.height, data }, { width, height, crop: "none" })
}

export function createJobRunner(environment: JobEnvironment): (job: ArtJob) => Promise<JobResult> {
  const chains = new Map<string, Promise<JobResult>>()
  return (job) => {
    const previous = chains.get(job.url)
    const result = previous ? previous.then(() => runJob(job, environment)) : runJob(job, environment)
    chains.set(job.url, result)
    void result.then(() => {
      if (chains.get(job.url) === result) chains.delete(job.url)
    })
    return result
  }
}
