export type Colour = number

export const colour = (hex: string): Colour => {
  const n = Number.parseInt(hex.slice(1, 7), 16)
  return (0xff000000 | ((n & 0xff) << 16) | (n & 0xff00) | (n >> 16)) >>> 0
}

const tones = (...hexes: string[]) => hexes.map(colour)

export const ICE = tones("#ffffff", "#d4f1ff", "#66c0f4", "#2a6f9a")
export const LOSS = tones("#ffffff", "#ffe1d4", "#ffb39a")
export const LIME = tones("#ffffff", "#dcf58a", "#a4d007")
export const GOLD = tones("#ffffff", "#fff3c4", "#f4c542", "#c98a12")
export const DUST = tones("#8fa8bf", "#c9d6e2")
export const SNOW = tones("#ffffff", "#d4f1ff", "#9fc4dd", "#66c0f4", "#2a6f9a", "#0b1118", "#0b1118")
export const INK = colour("#06090d")

export const clamp = (value: number, low = 0, high = 1): number => Math.min(high, Math.max(low, value))

export const between = (low: number, high: number): number => low + Math.random() * (high - low)

export const pick = <T>(choices: T[]): T => choices[Math.floor(Math.random() * choices.length)]

export const easeOut = (p: number): number => 1 - (1 - p) ** 3

export const spring = (p: number): number => (p >= 1 ? 0 : Math.cos(p * 9) * Math.exp(-5 * p))

const GRAIN = Array.from({ length: 4096 }, () => Math.random())

export function noise(x: number, y: number): number {
  const column = Math.floor(x)
  const row = Math.floor(y)
  const u = x - column
  const v = y - row
  const at = (a: number, b: number) => GRAIN[((row + b) * 57 + column + a) & 4095]
  const top = at(0, 0) + (at(1, 0) - at(0, 0)) * u
  const foot = at(0, 1) + (at(1, 1) - at(0, 1)) * u
  return top + (foot - top) * v
}

export const GLYPH_COLUMNS = 7

const GLYPHS: Record<string, string> = {
  "0": ".####.|##..##|##..##|##..##|##..##|##..##|.####.",
  "1": "..##..|.###..|..##..|..##..|..##..|..##..|.####.",
  "2": ".####.|##..##|....##|...##.|..##..|.##...|######",
  "3": ".####.|##..##|....##|..###.|....##|##..##|.####.",
  "4": "...##.|..###.|.####.|##.##.|######|...##.|...##.",
  "5": "######|##....|#####.|....##|....##|##..##|.####.",
  "6": ".####.|##....|##....|#####.|##..##|##..##|.####.",
  "7": "######|....##|...##.|..##..|..##..|.##...|.##...",
  "8": ".####.|##..##|##..##|.####.|##..##|##..##|.####.",
  "9": ".####.|##..##|##..##|.#####|....##|....##|.####.",
  "-": "......|......|......|.#####|.#####|......|......",
  "+": "......|..##..|..##..|######|..##..|..##..|......",
}

// The lit cells of a figure drawn in the effects' own six by seven letters.
export function litCells(figure: string): { column: number; row: number }[] {
  return [...figure].flatMap((glyph, place) =>
    (GLYPHS[glyph] ?? "")
      .split("|")
      .flatMap((cells, row) =>
        [...cells].flatMap((cell, at) => (cell === "#" ? [{ column: place * GLYPH_COLUMNS + at, row }] : [])),
      ),
  )
}
