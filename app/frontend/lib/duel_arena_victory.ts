import { letter, picture, piecesOf, shuffled, tilesOf, type Tile } from "./duel_arena_debris"
import { between, clamp, easeOut, GOLD, LIME, pick, type Colour } from "./duel_arena_palette"
import type { PixelLayer, Spot } from "./duel_arena_pixels"
import type { Portrait } from "./duel_arena_portrait"
import { SpelledVerdict } from "./duel_arena_verdict"
import type { Word } from "./duel_arena_word"

export const CONQUERED = "arena--conquered"

const SWEEP_MS = 300
const HANGS_MS = 500
const WRITES_MS = 440
const JOINS_MS = 380
const WRITTEN_MS = HANGS_MS + WRITES_MS + JOINS_MS
const SHINES_MS = 420
const STANDS_MS = 760
export const VICTORY_MS = WRITTEN_MS + STANDS_MS
const LONGEST_WAIT_MS = 5000
const DRAG = 2.6
const GRAVITY = 70
const RAYS = 14
const RAYS_OPEN_MS = 260
const TURNS_PER_MS = 0.00035
const SPARKS = 130
const RAIN = 110

type Shard = Tile & { struck: number; vx: number; vy: number; leaves: number; bend: number; goal: Tile }

const gold =
  ({ height }: Word) =>
  (_: number, row: number): Colour =>
    GOLD[row < height * 0.44 ? 1 : row < height * 0.72 ? 2 : 3]

// The beaten side breaks as a wave rises from the bar; its debris then writes the verdict, letter after letter, in gold.
export class Victory {
  readonly verdict: SpelledVerdict

  constructor(private readonly layer: PixelLayer) {
    this.verdict = new SpelledVerdict(layer, gold)
  }

  play(beaten: Portrait, word: Word, bar: number): void {
    const { layer } = this
    const middle = { x: Math.round(beaten.width / 2), y: Math.round(beaten.height / 2) }
    const tiles = tilesOf(word)
    const pieces = shuffled(piecesOf(beaten).filter((piece) => picture(piece, beaten)(0.5, 0.5)))
    if (!tiles.length || !pieces.length) return
    const shards = Array.from({ length: Math.max(pieces.length, tiles.length) }, (_, at) =>
      shardOf(pieces[at % pieces.length], tiles[at % tiles.length], word, bar),
    )
    this.throwSparks(beaten.width, bar)
    layer.show(
      LONGEST_WAIT_MS,
      (_, elapsed) => {
        const written = elapsed - WRITTEN_MS
        if (written > -RAYS_OPEN_MS) this.shine(middle, word, written + RAYS_OPEN_MS)
        for (const shard of shards) this.draw(shard, beaten, word, middle, elapsed)
        if (elapsed < SWEEP_MS) this.sweep(beaten.width, bar, elapsed / SWEEP_MS)
      },
      { fine: true },
    )
    layer.move(this, WRITTEN_MS, () => {}, {
      after: () => {
        this.verdict.form({ word, tiles, middle })
        this.burst(middle, word)
      },
    })
  }

  // Gold falls over the result as it opens.
  rain(): void {
    const { width, height } = this.layer.size()
    for (let i = 0; i < RAIN; i++) {
      const size = pick([1, 2, 2, 3])
      this.layer.throw({
        x: between(0, width),
        y: -4,
        vx: between(-14, 14),
        vy: between(0.35, 0.8) * height,
        width: size,
        height: size * pick([1, 2]),
        colour: pick([...GOLD, LIME[2]]),
        wait: between(0, 900),
        life: between(1100, 2200),
      })
    }
  }

  private draw(shard: Shard, beaten: Portrait, word: Word, middle: Spot, elapsed: number): void {
    const { goal, side, struck, leaves, bend } = shard
    const landed = elapsed - leaves - JOINS_MS
    if (landed >= 0) {
      const tone = landed < 50 ? GOLD[0] : this.glint(word, elapsed - WRITTEN_MS)
      return this.layer.square(middle.x + goal.x, middle.y + goal.y, goal.side, letter(word, goal, tone))
    }
    const from = flight(shard, Math.max(0, Math.min(elapsed, leaves) - struck) / 1000)
    const p = clamp((elapsed - leaves) / JOINS_MS)
    const k = p * p * (3 - 2 * p)
    const bent = Math.sin(Math.PI * k) * bend
    const hung = side - Math.max(0, side - 2 * goal.side) * easeOut(clamp((elapsed - struck) / SWEEP_MS))
    const lit = elapsed < struck ? 0 : 0.28 + 0.4 * (1 - clamp((elapsed - struck) / SWEEP_MS))
    this.layer.square(
      from.x + (middle.x + goal.x - from.x) * k + bent,
      from.y + (middle.y + goal.y - from.y) * k + bent * 0.5,
      hung + (goal.side - hung) * k,
      picture(shard, beaten),
      p > 0 ? GOLD[2] : LIME[2],
      p > 0 ? Math.max(0.28, clamp(p * 1.5)) : lit,
    )
  }

  // A band of light crosses the word once it is written.
  private glint(word: Word, written: number): (column: number, row: number) => Colour {
    const plain = gold(word)
    if (written < 0 || written > SHINES_MS) return plain
    const reach = word.height * 0.5
    const at = (written / SHINES_MS) * (word.width + 2 * reach) - reach
    return (column, row) => (Math.abs(column + row * 0.5 - at) < word.height * 0.13 ? GOLD[0] : plain(column, row))
  }

  private sweep(width: number, bar: number, p: number): void {
    const front = bar * (1 - easeOut(p))
    for (let trail = 0; trail < 14; trail++)
      this.layer.fill(0, front + trail, width, 1, LIME[trail < 2 ? 0 : trail < 6 ? 1 : 2], 1 - trail / 14)
  }

  // Rays turn slowly behind the word, thinner towards their end.
  private shine(middle: Spot, word: Word, open: number): void {
    const reach = (word.width / 2 + word.height * 0.35) * easeOut(clamp(open / RAYS_OPEN_MS))
    for (let ray = 0; ray < RAYS; ray++) {
      const angle = (ray / RAYS) * Math.PI * 2 + open * TURNS_PER_MS
      for (let far = 8; far < reach; far += 4) {
        const wide = Math.round(3 + far * 0.13)
        const [x, y] = [middle.x + Math.cos(angle) * far, middle.y + Math.sin(angle) * far * 0.62]
        this.layer.fill(x - wide / 2, y - wide / 2, wide, wide, GOLD[3], 0.5 * (1 - far / reach))
      }
    }
  }

  private burst(middle: Spot, word: Word): void {
    for (let i = 0; i < SPARKS; i++) {
      const way = pick([-1, 1])
      const size = pick([1, 2, 2, 3])
      this.layer.throw({
        x: middle.x + way * between(0, word.width / 2),
        y: middle.y + between(-0.3, 0.3) * word.height,
        vx: way * between(30, 320),
        vy: between(-260, 60),
        drag: 1.6,
        gravity: 240,
        width: size,
        height: size,
        colour: pick(GOLD),
        life: between(400, 900),
      })
    }
  }

  private throwSparks(width: number, bar: number): void {
    for (let i = 0; i < SPARKS; i++) {
      const size = pick([1, 2, 2, 3])
      this.layer.throw({
        x: between(0, width),
        y: bar,
        vx: between(-60, 60),
        vy: -between(120, 620),
        drag: 2.4,
        gravity: 120,
        width: size,
        height: size,
        colour: pick(LIME),
        wait: between(0, 90),
        life: between(260, 760),
      })
    }
  }
}

function flight({ x, y, vx, vy }: Shard, seconds: number): Spot {
  const gone = (1 - Math.exp(-DRAG * seconds)) / DRAG
  return { x: x + vx * gone, y: y + vy * gone + (GRAVITY * seconds * seconds) / 2 }
}

// A piece is struck when the wave reaches it, and joins the word at the turn of its own letter.
function shardOf(piece: Tile, goal: Tile, word: Word, bar: number): Shard {
  const away = clamp(Math.abs(bar - piece.y) / Math.max(1, bar))
  const force = 1 / Math.sqrt(piece.side / 7)
  return {
    ...piece,
    struck: away * SWEEP_MS * 0.7,
    vx: between(-150, 150) * force,
    vy: -between(30, 260) * force,
    leaves: HANGS_MS + clamp(goal.x / word.width + 0.5) * WRITES_MS * between(0.88, 1),
    bend: between(-34, 34),
    goal,
  }
}
