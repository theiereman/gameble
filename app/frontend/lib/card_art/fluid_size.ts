export type ArtSize = { width: number; height: number }

const CSS_PIXELS_PER_ART_PIXEL = 2

const SMALLEST_COARSE_ART = 100

export function artPixels(cssWidth: number, cssHeight: number, fallback: ArtSize, legible = false): ArtSize {
  const pixel = legible && cssHeight < SMALLEST_COARSE_ART ? 1 : CSS_PIXELS_PER_ART_PIXEL
  const width = Math.floor(cssWidth / pixel)
  const height = Math.floor(cssHeight / pixel)
  return width > 0 && height > 0 ? { width, height } : fallback
}

export function sameArtSize(a: ArtSize | undefined, b: ArtSize): boolean {
  return a !== undefined && a.width === b.width && a.height === b.height
}

export type Settle = { schedule(): void; cancel(): void }

export function settle(callback: () => void, delay: number): Settle {
  let timer: ReturnType<typeof setTimeout> | undefined
  const cancel = () => {
    if (timer !== undefined) clearTimeout(timer)
    timer = undefined
  }
  return {
    schedule() {
      cancel()
      timer = setTimeout(() => {
        timer = undefined
        callback()
      }, delay)
    },
    cancel,
  }
}
