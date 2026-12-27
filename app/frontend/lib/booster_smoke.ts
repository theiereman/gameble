import smokeUrl from "../images/pixel/capsule-smoke.png"

type Point = Readonly<{ x: number; y: number }>

// The cells of the sheet script/pixel_art/capsule_blast.mjs draws, one row per puff.
const ROWS = [
  { side: 40, frames: 11, top: 0 },
  { side: 40, frames: 11, top: 40 },
  { side: 64, frames: 15, top: 80 },
  { side: 64, frames: 15, top: 144 },
  { side: 24, frames: 9, top: 208 },
  { side: 24, frames: 9, top: 232 },
]
const [MEDIUM, LARGE, SMALL] = [0, 2, 4]

// A quick breath: scattered on a golden angle, gone in half a second.
const SIZES = [SMALL, MEDIUM, SMALL, MEDIUM, LARGE]
const COUNT = 15
const GOLDEN_ANGLE = 2.4
const OPACITY = 0.5
const OPACITY_WHEN_FADING = 0.3
const PIXEL = 2
const DRAW_EVERY = 1000 / 30

type Puff = Readonly<{ from: Point; dx: number; dy: number; row: (typeof ROWS)[number]; born: number; life: number }>

const slowing = (progress: number) => 1 - (1 - progress) ** 2.6

const puffsAround = (from: Point, delay: number): Puff[] =>
  Array.from({ length: COUNT }, (_, index) => {
    const angle = index * GOLDEN_ANGLE + Math.random() * 0.7
    const reach = 34 + Math.random() * 62
    return {
      from: { x: from.x + Math.cos(angle) * 20, y: from.y + Math.sin(angle) * 30 },
      dx: Math.cos(angle) * reach,
      dy: Math.sin(angle) * reach,
      row: ROWS[SIZES[index % SIZES.length] + (index % 2)],
      born: delay + Math.random() * 40,
      life: 300 + Math.random() * 260,
    }
  })

// The smoke of the blast, drawn at half the stage's pixels; its loop runs only while some is left.
export class SmokeBreath {
  private readonly sheet = new Image()
  private puffs: Puff[] = []
  private startedAt = 0
  private drawnAt = 0
  private frame = 0

  constructor(private readonly canvas: () => HTMLCanvasElement | null) {
    this.sheet.src = smokeUrl
  }

  // From a point of the page, once `delay` ms have passed.
  breathe(from: Point, delay: number): void {
    this.clear()
    const canvas = this.canvas()
    if (!canvas) return
    const box = canvas.getBoundingClientRect()
    canvas.width = Math.round(box.width / PIXEL)
    canvas.height = Math.round(box.height / PIXEL)
    this.puffs = puffsAround({ x: (from.x - box.left) / PIXEL, y: (from.y - box.top) / PIXEL }, delay)
    this.startedAt = performance.now()
    this.drawnAt = -Infinity
    this.next()
  }

  clear(): void {
    cancelAnimationFrame(this.frame)
    this.puffs = []
    const canvas = this.canvas()
    canvas?.getContext("2d")?.clearRect(0, 0, canvas.width, canvas.height)
  }

  private next(): void {
    this.frame = requestAnimationFrame((now) => this.step(now))
  }

  private step(now: number): void {
    const elapsed = now - this.startedAt
    this.puffs = this.puffs.filter(({ born, life }) => elapsed < born + life)
    const context = this.canvas()?.getContext("2d")
    if (!context || this.puffs.length === 0) {
      this.clear()
      return
    }
    if (now - this.drawnAt >= DRAW_EVERY - 1) {
      this.drawnAt = now
      this.draw(context, elapsed)
    }
    this.next()
  }

  private draw(context: CanvasRenderingContext2D, elapsed: number): void {
    context.clearRect(0, 0, context.canvas.width, context.canvas.height)
    if (!this.sheet.complete || this.sheet.naturalWidth === 0) return
    for (const { from, dx, dy, row, born, life } of this.puffs) {
      const progress = (elapsed - born) / life
      if (progress < 0) continue
      const { side, frames, top } = row
      const gone = slowing(progress)
      const [left, y] = [from.x + dx * gone - side / 2, from.y + dy * gone - side / 2]
      context.globalAlpha = progress > 0.8 ? OPACITY_WHEN_FADING : OPACITY
      context.drawImage(
        this.sheet,
        Math.floor(progress * frames) * side,
        top,
        side,
        side,
        Math.round(left),
        Math.round(y),
        side,
        side,
      )
    }
    context.globalAlpha = 1
  }
}
