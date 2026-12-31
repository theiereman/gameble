import { between, clamp, easeOut, ICE, LOSS, pick } from "./duel_arena_palette"
import type { PixelLayer, Spot } from "./duel_arena_pixels"
import type { Portrait } from "./duel_arena_portrait"
import type { Word } from "./duel_arena_word"

export const SHATTERED = "arena--shattered"

const FLASH_MS = 90
const GLOW_MS = 340
const RING_MS = 420
const BLAST_MS = 520
const GATHER_MS = 760
const STANDS_MS = 480
export const DEFEAT_MS = BLAST_MS + GATHER_MS + STANDS_MS
const LATEST_LEAVES = 0.4
const LONGEST_WAIT_MS = 4000
const LARGEST = 28
const DRAG = 3.4
const GRAVITY = 90
const RING_STEPS = 220
const SPARKS = 220

type Goal = Spot & { side: number }
type Debris = Goal & { vx: number; vy: number; leaves: number; bend: number; goal: Goal }
type Formed = { word: Word; goals: Goal[]; middle: Spot }

// A lost board blows up from its middle; its debris hangs in the air, then comes together as the verdict.
export class Defeat {
  private formed: Formed | null = null

  constructor(private readonly layer: PixelLayer) {}

  play(portrait: Portrait, word: Word): void {
    const { layer } = this
    const middle = { x: Math.round(portrait.width / 2), y: Math.round(portrait.height / 2) }
    const goals = goalsOf(word)
    if (!goals.length) return
    const pieces = shuffled(piecesOf(portrait))
    const debris = Array.from({ length: Math.max(pieces.length, goals.length) }, (_, at) =>
      blown(pieces[at % pieces.length], portrait, goals[at % goals.length]),
    )
    this.throwSparks(middle)
    layer.show(
      LONGEST_WAIT_MS,
      (_, elapsed) => {
        for (const piece of debris) this.draw(piece, portrait, word, middle, elapsed)
        if (elapsed < FLASH_MS)
          layer.fill(0, 0, portrait.width, portrait.height, ICE[0], 0.8 * (1 - elapsed / FLASH_MS))
        if (elapsed < RING_MS) this.ring(middle, elapsed / RING_MS)
      },
      { fine: true },
    )
    layer.move(this, BLAST_MS + GATHER_MS, () => {}, { after: () => (this.formed = { word, goals, middle }) })
  }

  // Once the result opens, the word shrinks into its place in the window; false when it never had time to form.
  settle(title: HTMLElement, ms: number, after: () => void): boolean {
    const { formed, layer } = this
    if (!formed) return false
    this.formed = null
    const { word, goals, middle } = formed
    const to = layer.centre(title)
    const shrunk = widthOf(title) / (2 * layer.scale) / word.width
    layer.show(
      ms,
      (p) => {
        const k = p * p * (3 - 2 * p)
        const size = 1 + (shrunk - 1) * k
        const [x, y] = [middle.x + (to.x - middle.x) * k, middle.y + (to.y - middle.y) * k]
        for (const goal of goals)
          layer.square(x + goal.x * size, y + goal.y * size, goal.side * size, letter(word, goal, LOSS[2]))
      },
      { fine: true },
    )
    layer.move(this, ms, () => {}, { after })
    return true
  }

  private draw(piece: Debris, portrait: Portrait, word: Word, middle: Spot, elapsed: number): void {
    const { goal, side, leaves, bend } = piece
    const stood = elapsed - BLAST_MS - GATHER_MS
    if (stood >= 0) {
      const tone = LOSS[stood < 60 ? 0 : stood < 130 ? 1 : 2]
      return this.layer.square(middle.x + goal.x, middle.y + goal.y, goal.side, letter(word, goal, tone))
    }
    const from = flight(piece, Math.min(elapsed, BLAST_MS + leaves * GATHER_MS) / 1000)
    const p = clamp(((elapsed - BLAST_MS) / GATHER_MS - leaves) / (1 - LATEST_LEAVES))
    const k = p * p * p * (p * (6 * p - 15) + 10)
    const bent = Math.sin(Math.PI * k) * bend
    const hung = side - Math.max(0, side - 2 * goal.side) * easeOut(clamp(elapsed / BLAST_MS))
    const glow = 0.45 * (1 - clamp(elapsed / GLOW_MS))
    this.layer.square(
      from.x + (middle.x + goal.x - from.x) * k + bent * 0.6,
      from.y + (middle.y + goal.y - from.y) * k + bent,
      hung + (goal.side - hung) * k,
      p < 1 ? picture(piece, portrait) : letter(word, goal, LOSS[1]),
      glow ? ICE[1] : LOSS[1],
      p < 1 ? glow || clamp(p * 1.4) : 0,
    )
  }

  private ring({ x, y }: Spot, p: number): void {
    const reach = x * easeOut(p)
    const tone = ICE[p < 0.3 ? 0 : p < 0.6 ? 1 : 2]
    for (let step = 0; step < RING_STEPS; step++) {
      const angle = (step / RING_STEPS) * Math.PI * 2
      if (Math.random() >= p) this.layer.fill(x + Math.cos(angle) * reach, y + Math.sin(angle) * reach, 3, 3, tone)
    }
  }

  private throwSparks(middle: Spot): void {
    for (let i = 0; i < SPARKS; i++) {
      const angle = between(0, Math.PI * 2)
      const speed = between(200, 1300)
      const side = pick([1, 2, 2, 3])
      this.layer.throw({
        ...middle,
        vx: Math.cos(angle) * speed,
        vy: Math.sin(angle) * speed,
        drag: 2.8,
        gravity: 60,
        width: side,
        height: side,
        colour: pick([ICE[0], ICE[1], ICE[2], LOSS[1], LOSS[2]]),
        life: between(300, 950),
      })
    }
  }
}

function widthOf(title: HTMLElement): number {
  const text = document.createRange()
  text.selectNodeContents(title)
  return text.getBoundingClientRect().width
}

const picture =
  ({ x, y, side }: Goal, { pixels, width }: Portrait) =>
  (across: number, down: number) =>
    pixels[(y - side / 2 + Math.floor(down * side)) * width + x - side / 2 + Math.floor(across * side)]

const letter =
  ({ lit, width, height }: Word, { x, y, side }: Goal, tone: number) =>
  (across: number, down: number) => {
    const column = Math.floor(width / 2) + x - side / 2 + Math.floor(across * side)
    const row = Math.floor(height / 2) + y - side / 2 + Math.floor(down * side)
    return lit(column, row) ? tone : 0
  }

function flight({ x, y, vx, vy }: Debris, seconds: number): Spot {
  const gone = (1 - Math.exp(-DRAG * seconds)) / DRAG
  return { x: x + vx * gone, y: y + vy * gone + (GRAVITY * seconds * seconds) / 2 }
}

// Squares of several sizes that cover the board.
function piecesOf({ width, height }: Portrait): Goal[] {
  const pieces: Goal[] = []
  const split = (column: number, row: number, side: number): void => {
    if (column >= width || row >= height) return
    if (side > LARGEST / 4 && Math.random() < (side === LARGEST ? 0.8 : 0.4)) {
      const half = side / 2
      for (const across of [0, half]) for (const down of [0, half]) split(column + across, row + down, half)
      return
    }
    pieces.push({ x: column + side / 2, y: row + side / 2, side })
  }
  for (let row = 0; row < height; row += LARGEST)
    for (let column = 0; column < width; column += LARGEST) split(column, row, LARGEST)
  return pieces
}

// The nearer the middle, the harder it is thrown.
function blown(piece: Goal, { width, height }: Portrait, goal: Goal): Debris {
  const [x, y] = [piece.x - width / 2, piece.y - height / 2]
  const near = 1 - Math.min(1, Math.hypot(x, y) / (width / 2))
  const force = (between(0.35, 1.5) * width * (0.7 + near)) / Math.sqrt(piece.side / 7)
  const angle = Math.atan2(y, x) + between(-0.45, 0.45)
  return {
    ...piece,
    vx: Math.cos(angle) * force,
    vy: Math.sin(angle) * force - between(0, 90),
    leaves: between(0, LATEST_LEAVES),
    bend: between(-46, 46),
    goal,
  }
}

// The tiles the letters are made of, placed from the middle of the word.
function goalsOf({ width, height, lit }: Word): Goal[] {
  const side = Math.max(2, Math.round(height / 40))
  const goals: Goal[] = []
  for (let row = 0; row < height; row += side)
    for (let column = 0; column < width; column += side) {
      const tile = Array.from({ length: side * side }, (_, at) =>
        lit(column + (at % side), row + Math.floor(at / side)),
      )
      if (tile.some(Boolean))
        goals.push({
          x: column + side / 2 - Math.floor(width / 2),
          y: row + side / 2 - Math.floor(height / 2),
          side,
        })
    }
  return shuffled(goals)
}

function shuffled<T>(items: T[]): T[] {
  for (let at = items.length - 1; at > 0; at--) {
    const other = Math.floor(Math.random() * (at + 1))
    ;[items[at], items[other]] = [items[other], items[at]]
  }
  return items
}
