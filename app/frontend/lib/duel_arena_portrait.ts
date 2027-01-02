import { boxOf } from "./duel_arena_turned"

export type Portrait = { pixels: Uint32Array; width: number; height: number }

const PAINT = /rgba?\([^)]+\)/
// The board is nearly as dark as the ground its debris flies over, so the whole of it is painted lighter than it is.
export const WHOLE = { parts: ".arena__table, .arena__dock", lighter: 1.7, lift: 24 }
export const BEATEN = { parts: ".arena-foe-hand, .arena-side--theirs, .arena-row--theirs", lighter: 1, lift: 0 }
const CLEAR = "rgba(0, 0, 0, 0)"

// The board, or some of its parts, in the effects' own pixels, close enough to break into debris: a browser gives no
// picture of its page, so the fill and the border of every element are painted again, with its drawn covers and its icons.
export function portraitOf(
  root: HTMLElement,
  sheet: HTMLCanvasElement,
  width: number,
  height: number,
  { parts, lighter, lift } = WHOLE,
): Portrait | null {
  sheet.width = width
  sheet.height = height
  const context = sheet.getContext?.("2d", { willReadFrequently: true })
  if (!context) return null
  const board = boxOf(root)
  context.imageSmoothingEnabled = false
  context.scale(width / board.width, height / board.height)
  context.translate(-board.left, -board.top)
  for (const element of root.querySelectorAll<HTMLElement>(`:is(${parts}), :is(${parts}) *`)) paint(context, element)
  const { data } = context.getImageData(0, 0, width, height)
  for (let at = 0; at < data.length; at++) if (at % 4 < 3) data[at] = data[at] * lighter + lift
  const pixels = new Uint32Array(data.buffer).map((pixel) => (pixel >>> 24 ? pixel : 0))
  return { pixels, width, height }
}

function paint(context: CanvasRenderingContext2D, element: HTMLElement): void {
  const { left, top, width, height } = boxOf(element)
  if (width < 2 || height < 2) return
  const style = getComputedStyle(element)
  if (style.visibility === "hidden" || style.opacity === "0") return
  if (element instanceof HTMLCanvasElement || ownImage(element)) {
    if (drawable(element)) context.drawImage(element, left, top, width, height)
    return
  }
  const fill = style.backgroundColor === CLEAR ? style.backgroundImage.match(PAINT)?.[0] : style.backgroundColor
  if (fill) {
    context.fillStyle = fill
    context.fillRect(left, top, width, height)
  }
  const edge = Number.parseFloat(style.borderTopWidth) || 0
  if (!edge) return
  context.strokeStyle = style.borderTopColor
  context.lineWidth = edge
  context.strokeRect(left + edge / 2, top + edge / 2, width - edge, height - edge)
}

const drawable = (picture: HTMLCanvasElement | HTMLImageElement): boolean =>
  picture instanceof HTMLCanvasElement ? picture.width > 0 && picture.height > 0 : picture.naturalWidth > 0

// An image from another site would lock the sheet it is drawn on.
const ownImage = (element: HTMLElement): element is HTMLImageElement =>
  element instanceof HTMLImageElement &&
  new URL(element.currentSrc || element.src, location.href).origin === location.origin
