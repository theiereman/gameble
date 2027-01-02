import type { Tile } from "./duel_arena_debris"
import { letter } from "./duel_arena_debris"
import type { PixelLayer, Spot } from "./duel_arena_pixels"
import { boxOf } from "./duel_arena_turned"
import type { Word } from "./duel_arena_word"

type Tone = Parameters<typeof letter>[2]
type Formed = { word: Word; tiles: Tile[]; middle: Spot }

// A verdict spelled over the board. Once the result opens, it shrinks into its place in the window.
export class SpelledVerdict {
  private formed: Formed | null = null

  constructor(
    private readonly layer: PixelLayer,
    private readonly toneOf: (word: Word) => Tone,
  ) {}

  form(formed: Formed): void {
    this.formed = formed
  }

  // False when the word never had time to form.
  settle(title: HTMLElement, ms: number, after: () => void): boolean {
    const { formed, layer } = this
    if (!formed) return false
    this.formed = null
    const { word, tiles, middle } = formed
    const tone = this.toneOf(word)
    const to = layer.centre(title)
    const shrunk = widthOf(title) / (2 * layer.scale) / word.width
    layer.show(
      ms,
      (p) => {
        const k = p * p * (3 - 2 * p)
        const size = 1 + (shrunk - 1) * k
        const [x, y] = [middle.x + (to.x - middle.x) * k, middle.y + (to.y - middle.y) * k]
        for (const tile of tiles)
          layer.square(x + tile.x * size, y + tile.y * size, tile.side * size, letter(word, tile, tone))
      },
      { fine: true },
    )
    layer.move(this, ms, () => {}, { after })
    return true
  }
}

function widthOf(title: HTMLElement): number {
  const text = document.createRange()
  text.selectNodeContents(title)
  return boxOf(text).width
}
