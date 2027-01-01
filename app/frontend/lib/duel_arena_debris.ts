import type { Spot } from "./duel_arena_pixels"
import type { Portrait } from "./duel_arena_portrait"
import type { Word } from "./duel_arena_word"

export type Tile = Spot & { side: number }

const LARGEST = 28

export const picture =
  ({ x, y, side }: Tile, { pixels, width }: Portrait) =>
  (across: number, down: number) =>
    pixels[(y - side / 2 + Math.floor(down * side)) * width + x - side / 2 + Math.floor(across * side)]

// What a tile of the word shows: one tone, or one that changes with the place it is at in the word.
export const letter =
  ({ lit, width, height }: Word, { x, y, side }: Tile, tone: number | ((column: number, row: number) => number)) =>
  (across: number, down: number) => {
    const column = Math.floor(width / 2) + x - side / 2 + Math.floor(across * side)
    const row = Math.floor(height / 2) + y - side / 2 + Math.floor(down * side)
    if (!lit(column, row)) return 0
    return typeof tone === "number" ? tone : tone(column, row)
  }

// Squares of several sizes that cover the board.
export function piecesOf({ width, height }: Portrait): Tile[] {
  const pieces: Tile[] = []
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

// The tiles the letters are made of, placed from the middle of the word.
export function tilesOf({ width, height, lit }: Word): Tile[] {
  const side = Math.max(2, Math.round(height / 40))
  const tiles: Tile[] = []
  for (let row = 0; row < height; row += side)
    for (let column = 0; column < width; column += side) {
      const tile = Array.from({ length: side * side }, (_, at) =>
        lit(column + (at % side), row + Math.floor(at / side)),
      )
      if (tile.some(Boolean))
        tiles.push({
          x: column + side / 2 - Math.floor(width / 2),
          y: row + side / 2 - Math.floor(height / 2),
          side,
        })
    }
  return shuffled(tiles)
}

export function shuffled<T>(items: T[]): T[] {
  for (let at = items.length - 1; at > 0; at--) {
    const other = Math.floor(Math.random() * (at + 1))
    ;[items[at], items[other]] = [items[other], items[at]]
  }
  return items
}
