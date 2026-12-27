import embersUrl from "../images/pixel/capsule-embers.png"

// The tones an ember cools through, the ones script/pixel_art/capsule_blast.mjs
// draws: eight across its sheet, hot then blue, small then large, dim then lit down.
const HOT = ["#fffdf0", "#fff3c4", "#ffd75e", "#ffb02a", "#ff8a1f", "#d9541e", "#8c2f18", "#4a1d18"]
const BLUE = ["#ffffff", "#d2efff", "#9ad6f8", "#66c0f4", "#4796c6", "#2a6f9a", "#1f4a68", "#17324a"]
const CELL = 8
const PIXEL = 2
const COOLING = 6.5
const SHRINKS_AT = 0.7
const DIMS_AT = 0.75
const FLICKERS_PER_SECOND = 12
const TAIL_SECONDS = 0.045
const SLOW = 120

export type Ember = Readonly<{ large: boolean; blue: boolean; beat: number }>

type Flight = Readonly<{
  x: number
  y: number
  vx: number
  vy: number
  age: number
  seconds: number
  floor: number
}>

const inPixels = (value: number) => Math.round(value / PIXEL)

// A line of whole pixels, laid in straight runs rather than one by one.
function drawLine(context: CanvasRenderingContext2D, x0: number, y0: number, x1: number, y1: number): void {
  const [wide, tall] = [x1 - x0, y1 - y0]
  const flat = Math.abs(wide) >= Math.abs(tall)
  const runs = Math.min(Math.abs(wide), Math.abs(tall)) + 1
  for (let run = 0; run < runs; run++) {
    const [from, to] = [run / runs, (run + 1) / runs]
    const [left, right] = flat
      ? [x0 + wide * from, x0 + wide * to].sort((a, b) => a - b)
      : [x0 + Math.sign(wide) * run, x0 + Math.sign(wide) * run + 1]
    const [top, bottom] = flat
      ? [y0 + Math.sign(tall) * run, y0 + Math.sign(tall) * run + 1]
      : [y0 + tall * from, y0 + tall * to].sort((a, b) => a - b)
    const [x, y] = [Math.round(left), Math.round(top)]
    context.fillRect(
      x * PIXEL,
      y * PIXEL,
      Math.max(1, Math.round(right) - x) * PIXEL,
      Math.max(1, Math.round(bottom) - y) * PIXEL,
    )
  }
}

export class Embers {
  private readonly sheet = new Image()

  constructor() {
    this.sheet.src = embersUrl
  }

  pick(): Ember {
    return { large: Math.random() < 0.7, blue: Math.random() < 0.14, beat: Math.floor(Math.random() * 9) }
  }

  // White-hot and drawn out while it flies fast, then a flickering point that cools to a dull red.
  draw(context: CanvasRenderingContext2D, { large, blue, beat }: Ember, flight: Flight): void {
    const { x, y, vx, vy, age, seconds, floor } = flight
    const tone = Math.floor(age * COOLING)
    if (Math.hypot(vx, vy) > SLOW) {
      context.fillStyle = (blue ? BLUE : HOT)[Math.min(HOT.length - 1, tone + 3)]
      const tail = { x: x - vx * TAIL_SECONDS, y: Math.min(floor, y - vy * TAIL_SECONDS) }
      drawLine(context, inPixels(tail.x), inPixels(tail.y), inPixels(x), inPixels(y))
    }
    if (!this.sheet.complete || this.sheet.naturalWidth === 0) return
    const lit = age < DIMS_AT && Math.floor(seconds * FLICKERS_PER_SECOND + beat) % 4 !== 0
    const row = (blue ? 4 : 0) + (large && age <= SHRINKS_AT ? 2 : 0) + (lit ? 1 : 0)
    const side = CELL * PIXEL
    context.imageSmoothingEnabled = false
    context.drawImage(
      this.sheet,
      tone * CELL,
      row * CELL,
      CELL,
      CELL,
      inPixels(x) * PIXEL - side / 2,
      inPixels(y) * PIXEL - side / 2,
      side,
      side,
    )
  }
}
