import { clamp, GLYPH_COLUMNS, INK, litCells, type Colour } from "./duel_arena_palette"
import { boxOf } from "./duel_arena_turned"

export type Pose = { x?: number; y?: number; wide?: number; tall?: number; turn?: number }
export type Spot = { x: number; y: number }

type Bit = Spot & {
  vx: number
  vy: number
  colour: Colour
  life: number
  width?: number
  height?: number
  dash?: boolean
  drag?: number
  gravity?: number
  wait?: number
}

type LiveBit = Bit & { born: number }
type Drawing = { from: number; ms: number; fine: boolean; draw: (progress: number, elapsed: number) => void }
type Motion = Ends & { from: number; ms: number; draw: (progress: number) => void }

// `after` runs once the motion has played out, `clean` also when it is cut short or replaced.
type Ends = { clean?: () => void; after?: () => void }

const SLOT_WIDTH = 172
const SLOT_HEIGHT = 258
const DITHER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5].map((step) => (step + 0.5) / 16)
const within = (share: number) => clamp(share, 0, 0.999)
const LONGEST_FRAME_MS = 40
const BEAT_MS = 1000 / 30
const BLINKS_FOR_MS = 400

// The board's effects: square pixels twice the size of the drawing's, never blended, on one clock that also moves the
// cards, so that the pause on an impact holds everything at once.
export class PixelLayer {
  private readonly context: CanvasRenderingContext2D | null
  private image: ImageData | null = null
  private pixels = new Uint32Array(0)
  private width = 0
  private height = 0
  private now = 0
  private held = 0
  private last: number | null = null
  private frame = 0
  private stale = false
  private bits: LiveBit[] = []
  private drawings: Drawing[] = []
  private motions = new Map<object, Motion>()
  scale = 1
  // A slot in the layer's own pixels: always as wide, and as tall as its board draws it.
  slot = { width: SLOT_WIDTH / 2, height: SLOT_HEIGHT / 2 }

  constructor(
    private readonly root: HTMLElement,
    canvas: HTMLCanvasElement | null,
  ) {
    this.context = canvas?.getContext?.("2d") ?? null
  }

  centre(element: Element): Spot {
    this.fit()
    const rect = boxOf(element)
    const board = boxOf(this.root)
    const cell = 2 * this.scale
    return {
      x: Math.round((rect.left - board.left + rect.width / 2) / cell),
      y: Math.round((rect.top - board.top + rect.height / 2) / cell),
    }
  }

  // Runs `draw` from 0 to 1 on the effects' clock, instead of what was moving the same owner.
  move(owner: object, ms: number, draw: (progress: number) => void, ends: Ends = {}): void {
    this.fit()
    this.motions.get(owner)?.clean?.()
    this.motions.set(owner, { from: this.now, ms, draw, ...ends })
    draw(0)
    this.wake()
  }

  // Moves an element in pixels of the drawing.
  place(element: HTMLElement, ms: number, at: (progress: number) => Pose, after: () => void = () => {}): void {
    const { scale } = this
    this.move(
      element,
      ms,
      (p) => {
        const { x = 0, y = 0, wide = 1, tall = 1, turn = 0 } = at(p)
        const [left, top] = [Math.round(x * scale), Math.round(y * scale)]
        element.style.transform = `translate(${left}px, ${top}px) scale(${wide.toFixed(3)}, ${tall.toFixed(3)}) rotate(${turn.toFixed(1)}deg)`
      },
      { clean: () => element.style.removeProperty("transform"), after },
    )
  }

  show(ms: number, draw: Drawing["draw"], { delay = 0, fine = false } = {}): void {
    this.fit()
    this.drawings.push({ from: this.now + delay, ms, fine, draw })
    this.wake()
  }

  throw(bit: Bit): void {
    this.bits.push({ ...bit, born: this.now + (bit.wait ?? 0) })
    this.wake()
  }

  hold(ms: number): void {
    this.held = Math.max(this.held, ms)
  }

  clear(): void {
    const running = [...this.motions.values()]
    this.motions.clear()
    this.bits = []
    this.drawings = []
    this.held = 0
    running.forEach((motion) => motion.clean?.())
    this.wipe()
    window.cancelAnimationFrame(this.frame)
    this.frame = 0
    this.last = null
  }

  fill(x: number, y: number, width: number, height: number, colour: Colour, density = 1): void {
    const left = Math.round(x)
    const top = Math.round(y)
    for (let row = Math.max(top, 0); row < Math.min(top + height, this.height); row++)
      for (let column = Math.max(left, 0); column < Math.min(left + width, this.width); column++)
        if (density >= 1 || DITHER[((row & 3) << 2) | (column & 3)] < density)
          this.pixels[row * this.width + column] = colour
  }

  size(): { width: number; height: number } {
    this.fit()
    return { width: this.width, height: this.height }
  }

  // A square around a point, coloured from what it shows at each place of it, that turns to one tone as `turned` grows.
  square(
    x: number,
    y: number,
    side: number,
    shows: (across: number, down: number) => Colour,
    tone = 0,
    turned = 0,
  ): void {
    const [left, top] = [x - side / 2, y - side / 2]
    for (let row = Math.max(Math.round(top), 0); row < Math.min(Math.round(top + side), this.height); row++)
      for (
        let column = Math.max(Math.round(left), 0);
        column < Math.min(Math.round(left + side), this.width);
        column++
      ) {
        const turns = DITHER[((row & 3) << 2) | (column & 3)] < turned
        const shown = turns ? tone : shows(within((column + 0.5 - left) / side), within((row + 0.5 - top) / side))
        if (shown) this.pixels[row * this.width + column] = shown
      }
  }

  outline(x: number, y: number, width: number, height: number, colour: Colour, density = 1): void {
    this.fill(x, y, width, 1, colour, density)
    this.fill(x, y + height - 1, width, 1, colour, density)
    this.fill(x, y + 1, 1, height - 2, colour, density)
    this.fill(x + width - 1, y + 1, 1, height - 2, colour, density)
  }

  write(figure: string, x: number, y: number, size: number, tones: Colour[], density = 1): void {
    const left = x - ((figure.length * GLYPH_COLUMNS - 1) * size) / 2
    const top = y - 3.5 * size
    const cells = litCells(figure)
    for (const { column, row } of cells)
      this.fill(left + column * size - 2, top + row * size - 2, size + 4, size + 5, INK, density)
    for (const { column, row } of cells)
      this.fill(left + column * size, top + row * size, size, size, tones[row < 2 ? 0 : row < 4 ? 1 : 2], density)
  }

  // One layer pixel is two of the drawing's, whatever the size the board is shown at.
  private fit(): void {
    if (this.frame) return
    const rect = boxOf(this.root)
    const firstSlot = this.root.querySelector(".arena-slot")
    const slot = firstSlot && boxOf(firstSlot)
    this.scale = (slot?.width || SLOT_WIDTH) / SLOT_WIDTH
    this.slot = { width: SLOT_WIDTH / 2, height: (slot?.height || SLOT_HEIGHT * this.scale) / (2 * this.scale) }
    const width = Math.max(1, Math.round(rect.width / (2 * this.scale)))
    const height = Math.max(1, Math.round(rect.height / (2 * this.scale)))
    if (!this.context) return
    const { canvas } = this.context
    if (this.image && canvas.width === width && canvas.height === height) return
    canvas.width = this.width = width
    canvas.height = this.height = height
    this.image = this.context.createImageData(width, height)
    this.pixels = new Uint32Array(this.image.data.buffer)
  }

  private wake(): void {
    this.frame ||= window.requestAnimationFrame((time) => this.tick(time))
  }

  private tick(time: number): void {
    const elapsed = Math.min(LONGEST_FRAME_MS, this.last === null ? 0 : time - this.last)
    this.last = time
    if (this.held > 0) this.held -= elapsed
    else {
      this.now += elapsed
      this.advance()
      this.paint(elapsed / 1000)
    }
    this.frame = 0
    if (this.bits.length || this.drawings.length || this.motions.size || this.stale) this.wake()
    else this.last = null
  }

  private advance(): void {
    for (const [owner, motion] of [...this.motions]) {
      const progress = clamp((this.now - motion.from) / motion.ms)
      motion.draw(progress)
      if (progress < 1 || this.motions.get(owner) !== motion) continue
      this.motions.delete(owner)
      motion.clean?.()
      motion.after?.()
    }
  }

  private paint(seconds: number): void {
    this.bits = this.bits.filter((bit) => this.now - bit.born < bit.life)
    this.drawings = this.drawings.filter((drawing) => this.now - drawing.from < drawing.ms)
    if (!this.context || !this.image) return
    if (!this.bits.length && !this.drawings.length) return this.wipe()
    this.stale = true
    this.pixels.fill(0)
    for (const bit of this.bits) if (this.now >= bit.born) this.paintBit(bit, seconds)
    for (const { from, ms, fine, draw } of this.drawings) {
      const elapsed = this.now - from
      const shown = fine ? elapsed : Math.floor(elapsed / BEAT_MS) * BEAT_MS
      if (elapsed >= 0) draw(shown / ms, shown)
    }
    this.context.putImageData(this.image, 0, 0)
  }

  private paintBit(bit: LiveBit, seconds: number): void {
    const age = this.now - bit.born
    const kept = Math.exp(-(bit.drag ?? 0) * seconds)
    bit.vx *= kept
    bit.vy = bit.vy * kept + (bit.gravity ?? 0) * seconds
    bit.x += bit.vx * seconds
    bit.y += bit.vy * seconds
    const { width = 1, height = 1 } = bit
    if (bit.dash) {
      const long = Math.max(1, Math.round(width * (1 - (age / bit.life) * 0.7)))
      this.fill(bit.vx < 0 ? bit.x - width : bit.x, bit.y, long, height, bit.colour)
    } else if (bit.life - age > BLINKS_FOR_MS || !(Math.floor(age / 50) & 1))
      this.fill(bit.x, bit.y, width, height, bit.colour)
  }

  private wipe(): void {
    this.stale = false
    this.pixels.fill(0)
    if (this.context && this.image) this.context.putImageData(this.image, 0, 0)
  }
}
