// @vitest-environment happy-dom
import { describe, expect, it, vi } from "vitest"
import { Defeat, DEFEAT_MS } from "./duel_arena_defeat"
import { Victory, VICTORY_MS } from "./duel_arena_victory"
import type { PixelLayer } from "./duel_arena_pixels"
import type { Word } from "./duel_arena_word"

const WIDTH = 120
const HEIGHT = 80
const BOARD = 0xff112233

const portrait = { width: WIDTH, height: HEIGHT, pixels: new Uint32Array(WIDTH * HEIGHT).fill(BOARD) }
const word: Word = { width: 40, height: 80, lit: (x, y) => x >= 10 && x < 30 && y >= 20 && y < 60 }
const title = () => document.createElement("h2")

// The layer without its canvas: `at` paints what stands on the board so long after the blast.
function layer() {
  let paint: (progress: number, elapsed: number) => void = () => {}
  let formed = () => {}
  let covered = new Set<string>()
  const stub = {
    scale: 1,
    centre: () => ({ x: 0, y: 0 }),
    fill: vi.fn(),
    throw: vi.fn(),
    show: (_: number, draw: typeof paint) => (paint = draw),
    move: (_owner: object, _ms: number, _draw: unknown, { after }: { after: () => void }) => (formed = after),
    square: (x: number, y: number, side: number, shows: (across: number, down: number) => number) => {
      for (let row = 0; row < side; row++)
        for (let column = 0; column < side; column++)
          if (shows((column + 0.5) / side, (row + 0.5) / side))
            covered.add(`${Math.round(x - side / 2) + column},${Math.round(y - side / 2) + row}`)
    },
  }
  const at = (elapsed: number) => {
    covered = new Set()
    paint(0, elapsed)
    return covered
  }
  return { layer: stub as unknown as PixelLayer, at, form: () => formed() }
}

describe("a lost board", () => {
  it("covers the whole screen as it blows up, then spells the verdict in its middle and nothing else", () => {
    const { layer: pixels, at } = layer()
    new Defeat(pixels).play(portrait, word)

    expect(at(0).size).toBeGreaterThanOrEqual(WIDTH * HEIGHT)
    const letters = at(DEFEAT_MS)
    expect(letters.size).toBe(20 * 40)
    expect(letters).toContain(`${WIDTH / 2 - 10},${HEIGHT / 2 - 20}`)
    expect(letters).not.toContain(`${WIDTH / 2 - 11},${HEIGHT / 2 - 20}`)
  })

  it("hands the word to the result only when it had time to form", () => {
    const { layer: pixels, form } = layer()
    const defeat = new Defeat(pixels)
    defeat.play(portrait, word)

    expect(defeat.verdict.settle(title(), 100, () => {})).toBe(false)
    form()
    expect(defeat.verdict.settle(title(), 100, () => {})).toBe(true)
    expect(defeat.verdict.settle(title(), 100, () => {})).toBe(false)
  })
})

describe("a won board", () => {
  const beaten = { ...portrait, pixels: portrait.pixels.map((pixel, at) => (at < (WIDTH * HEIGHT) / 2 ? pixel : 0)) }

  it("breaks up the beaten half alone, then spells the verdict in the middle of the board", () => {
    const { layer: pixels, at } = layer()
    new Victory(pixels).play(beaten, word, HEIGHT / 2)

    const whole = at(0)
    expect(whole).toContain("3,3")
    expect(whole).not.toContain(`3,${HEIGHT - 3}`)
    const letters = at(VICTORY_MS)
    expect(letters.size).toBe(20 * 40)
    expect(letters).toContain(`${WIDTH / 2 - 10},${HEIGHT / 2 - 20}`)
  })

  it("leaves the board alone when nothing of the beaten side can be drawn", () => {
    const { layer: pixels, form } = layer()
    const victory = new Victory(pixels)
    victory.play({ ...portrait, pixels: new Uint32Array(WIDTH * HEIGHT) }, word, HEIGHT / 2)
    form()

    expect(victory.verdict.settle(title(), 100, () => {})).toBe(false)
  })
})
