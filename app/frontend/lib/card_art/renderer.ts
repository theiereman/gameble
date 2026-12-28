import { abortError, ArtMissingError } from "./errors"
import { renderPlain, type PlainRenderer } from "./plain"
import { drawPlanes, planePlaces, type Lean } from "./planes"
import type { ArtJob, JobRequest, JobResponse, JobResult } from "./worker_job"

export type RenderArtOptions = {
  width: number
  height: number
  paletteWidth?: number
  paletteHeight?: number
  colors?: number
  depths?: readonly number[]
  signal?: AbortSignal
}

export type LeanOptions = Pick<RenderArtOptions, "width" | "height" | "paletteWidth" | "paletteHeight"> & {
  depths: readonly number[]
}

export type RenderResult = "drawn" | "plain"

export type ArtWorker = {
  postMessage(message: JobRequest): void
  addEventListener(type: "message", listener: (event: MessageEvent<JobResponse>) => void): void
  addEventListener(type: "error", listener: () => void): void
  terminate(): void
}

export type ArtRendererOptions = {
  concurrency?: number
  cacheLimit?: number
  cachePixels?: number
  planeZoom?: () => number
  createWorker?: () => ArtWorker
  supported?: () => boolean
  plain?: PlainRenderer
}

export type ArtRenderer = {
  render(url: string, canvas: HTMLCanvasElement, options: RenderArtOptions): Promise<RenderResult>
  lean(url: string, canvas: HTMLCanvasElement, lean: Lean, options: LeanOptions): boolean
  dispose(): void
}

export const DEFAULT_COLORS = 32
export const DEFAULT_CONCURRENCY = 3
export const DEFAULT_CACHE_LIMIT = 120
export const DEFAULT_CACHE_PIXELS = 16_000_000

const CSS_PIXELS_PER_ART_PIXEL = 2
const SHARPEST_RATIO = 2

function screenZoom(): number {
  return CSS_PIXELS_PER_ART_PIXEL * Math.min(SHARPEST_RATIO, Math.ceil(window.devicePixelRatio || 1))
}

type Settled = JobResult | { status: "disposed" }

type Job = {
  id: number
  key: string
  request: ArtJob
  waiters: number
  running: boolean
  promise: Promise<Settled>
  settle: (result: Settled) => void
}

export function createArtRenderer({
  concurrency = DEFAULT_CONCURRENCY,
  cacheLimit = DEFAULT_CACHE_LIMIT,
  cachePixels = DEFAULT_CACHE_PIXELS,
  planeZoom = screenZoom,
  createWorker = startWorker,
  supported = browserSupported,
  plain = renderPlain,
}: ArtRendererOptions = {}): ArtRenderer {
  if (!Number.isInteger(concurrency) || concurrency < 2 || concurrency > 4) {
    throw new RangeError(`concurrency must be an integer from 2 to 4, got ${concurrency}`)
  }
  assertSize("cacheLimit", cacheLimit)

  let mode: "worker" | "plain" | undefined
  let worker: ArtWorker | undefined
  let nextId = 1
  const cache = new Map<string, ImageBitmap>()
  const pending = new Map<string, Job>()
  const queue: Job[] = []
  const running = new Map<number, Job>()
  const leaned = new WeakMap<HTMLCanvasElement, string>()

  function useWorker(): boolean {
    mode ??= supported() ? "worker" : "plain"
    return mode === "worker"
  }

  function ensureWorker(): ArtWorker | undefined {
    if (worker) return worker
    try {
      const started = createWorker()
      started.addEventListener("message", (event: MessageEvent<JobResponse>) => {
        if (worker === started) finish(event.data)
      })
      started.addEventListener("error", () => {
        if (worker === started) fallBack()
      })
      worker = started
    } catch {
      fallBack()
    }
    return worker
  }

  function fallBack(): void {
    mode = "plain"
    stop({ status: "unsupported" })
  }

  function stop(result: Settled): void {
    worker?.terminate()
    worker = undefined
    const jobs = [...running.values(), ...queue]
    running.clear()
    queue.length = 0
    pending.clear()
    for (const job of jobs) job.settle(result)
  }

  function finish({ id, ...result }: JobResponse): void {
    const job = running.get(id)
    if (!job) {
      if (result.status === "drawn") result.bitmap.close()
      return
    }
    running.delete(id)
    pending.delete(job.key)
    if (result.status === "drawn") store(job.key, result.bitmap)
    if (result.status === "unsupported") fallBack()
    job.settle(result)
    pump()
  }

  function store(key: string, bitmap: ImageBitmap): void {
    const previous = cache.get(key)
    if (previous && previous !== bitmap) previous.close()
    cache.delete(key)
    cache.set(key, bitmap)
    while (cache.size > cacheLimit || (cache.size > 1 && cachedPixels() > cachePixels)) {
      const oldest = cache.keys().next().value!
      cache.get(oldest)!.close()
      cache.delete(oldest)
    }
  }

  function cachedPixels(): number {
    return [...cache.values()].reduce((sum, { width, height }) => sum + width * height, 0)
  }

  function recall(key: string): ImageBitmap | undefined {
    const bitmap = cache.get(key)
    if (bitmap) {
      cache.delete(key)
      cache.set(key, bitmap)
    }
    return bitmap
  }

  function pump(): void {
    while (running.size < concurrency && queue.length > 0) {
      const started = ensureWorker()
      if (!started) return
      const job = queue.shift()!
      job.running = true
      running.set(job.id, job)
      started.postMessage({ id: job.id, ...job.request })
    }
  }

  function jobFor(key: string, request: ArtJob): Job {
    const existing = pending.get(key)
    if (existing) return existing
    let settle!: (result: Settled) => void
    const promise = new Promise<Settled>((resolve) => {
      settle = resolve
    })
    const job: Job = { id: nextId++, key, request, waiters: 0, running: false, promise, settle }
    pending.set(key, job)
    queue.push(job)
    pump()
    return job
  }

  function wait(job: Job, signal: AbortSignal | undefined): Promise<Settled> {
    job.waiters++
    if (!signal) return job.promise
    return new Promise<Settled>((resolve, reject) => {
      const onAbort = () => {
        release(job)
        reject(abortError())
      }
      signal.addEventListener("abort", onAbort, { once: true })
      void job.promise.then((result) => {
        signal.removeEventListener("abort", onAbort)
        resolve(result)
      })
    })
  }

  function release(job: Job): void {
    job.waiters--
    if (job.waiters > 0 || job.running || pending.get(job.key) !== job) return
    pending.delete(job.key)
    const index = queue.indexOf(job)
    if (index !== -1) queue.splice(index, 1)
  }

  async function render(url: string, canvas: HTMLCanvasElement, options: RenderArtOptions): Promise<RenderResult> {
    const { width, height, paletteWidth = width, paletteHeight = height, colors = DEFAULT_COLORS } = options
    const { depths = [], signal } = options
    const planes = depths.length || undefined
    const zoom = planes && planeZoom()
    leaned.delete(canvas)
    assertSize("width", width)
    assertSize("height", height)
    assertSize("paletteWidth", paletteWidth)
    assertSize("paletteHeight", paletteHeight)
    assertColors(colors)
    if (signal?.aborted) throw abortError()

    const key = keyOf(url, { width, height, paletteWidth, paletteHeight, colors, planes, zoom })
    const cached = recall(key)
    if (cached) {
      draw(canvas, cached, { width, height, zoom }, depths)
      return "drawn"
    }

    const plainly = async (): Promise<RenderResult> => {
      await plain(url, canvas, { width, height, planes, zoom, signal })
      return "plain"
    }
    if (!useWorker()) return plainly()

    const result = await wait(
      jobFor(key, { url, width, height, paletteWidth, paletteHeight, colors, planes, zoom }),
      signal,
    )
    if (signal?.aborted) throw abortError()
    switch (result.status) {
      case "drawn":
        draw(canvas, result.bitmap, { width, height, zoom }, depths)
        return "drawn"
      case "missing":
        throw new ArtMissingError(url)
      case "disposed":
        throw abortError()
      case "cors":
      case "unsupported":
        return plainly()
    }
  }

  function lean(url: string, canvas: HTMLCanvasElement, lean: Lean, options: LeanOptions): boolean {
    const { width, height, paletteWidth = width, paletteHeight = height, depths } = options
    const planes = depths.length
    const zoom = planeZoom()
    const key = keyOf(url, { width, height, paletteWidth, paletteHeight, colors: DEFAULT_COLORS, planes, zoom })
    const sprite = recall(key)
    if (!sprite) return false
    const view = { width, height, lean, zoom }
    const places = JSON.stringify([zoom, planePlaces(depths, view)])
    if (leaned.get(canvas) === places) return true
    drawPlanes(sized(canvas, width * zoom, height * zoom), sprite, depths, view)
    leaned.set(canvas, places)
    return true
  }

  function dispose(): void {
    stop({ status: "disposed" })
    for (const bitmap of cache.values()) bitmap.close()
    cache.clear()
    mode = undefined
  }

  return { render, lean, dispose }
}

function keyOf(url: string, job: Omit<ArtJob, "url">): string {
  const { width, height, paletteWidth, paletteHeight, colors, planes, zoom } = job
  return `${url}|${width}x${height}|${colors}|${paletteWidth}x${paletteHeight}|${planes ?? 0}x${zoom ?? 1}`
}

function sized(canvas: HTMLCanvasElement, width: number, height: number): CanvasRenderingContext2D {
  const context = canvas.getContext("2d")
  if (!context) throw new Error("No 2D context on the target canvas")
  if (canvas.width !== width) canvas.width = width
  if (canvas.height !== height) canvas.height = height
  return context
}

function draw(
  canvas: HTMLCanvasElement,
  bitmap: ImageBitmap,
  { width, height, zoom = 1 }: { width: number; height: number; zoom?: number },
  depths: readonly number[],
): void {
  const context = canvas.getContext("2d")
  if (!context) throw new Error("No 2D context on the target canvas")
  canvas.width = width * zoom
  canvas.height = height * zoom
  if (depths.length > 0) drawPlanes(context, bitmap, depths, { width, height, zoom })
  else context.drawImage(bitmap, 0, 0)
}

function assertSize(name: string, value: number): void {
  if (!Number.isInteger(value) || value <= 0) {
    throw new RangeError(`${name} must be a positive integer, got ${value}`)
  }
}

function assertColors(colors: number): void {
  if (!Number.isInteger(colors) || colors < 1 || colors > 256) {
    throw new RangeError(`colors must be an integer from 1 to 256, got ${colors}`)
  }
}

function browserSupported(): boolean {
  return (
    typeof Worker !== "undefined" && typeof OffscreenCanvas !== "undefined" && typeof createImageBitmap !== "undefined"
  )
}

function startWorker(): ArtWorker {
  return new Worker(new URL("./worker.ts", import.meta.url), { type: "module" })
}

let shared: ArtRenderer | undefined

export function leanArt(url: string, canvas: HTMLCanvasElement, lean: Lean, options: LeanOptions): boolean {
  return shared?.lean(url, canvas, lean, options) ?? false
}

export function renderArt(url: string, canvas: HTMLCanvasElement, options: RenderArtOptions): Promise<RenderResult> {
  shared ??= createArtRenderer()
  return shared.render(url, canvas, options)
}
