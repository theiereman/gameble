export type Word = { width: number; height: number; lit: (x: number, y: number) => boolean }

const SAMPLE = 100
const LINE = 1.25
const LIT = 128

// A title in its own font, as large as the room it is given, as pixels that are lit or not.
export function wordOf(
  title: HTMLElement,
  sheet: HTMLCanvasElement,
  room: { width: number; height: number },
): Word | null {
  const text = (title.textContent ?? "").trim().toLocaleUpperCase(document.documentElement.lang || undefined)
  // A canvas cloned from a template belongs to a document without fonts.
  document.adoptNode(sheet)
  const context = sheet.getContext?.("2d", { willReadFrequently: true })
  if (!context || !text) return null
  const { fontFamily } = getComputedStyle(title)
  context.font = `${SAMPLE}px ${fontFamily}`
  const size = Math.floor(Math.min((room.width / context.measureText(text).width) * SAMPLE, room.height / LINE))
  context.font = `${size}px ${fontFamily}`
  sheet.width = Math.ceil(context.measureText(text).width)
  sheet.height = Math.ceil(size * LINE)
  context.font = `${size}px ${fontFamily}`
  context.fillText(text, 0, size)
  const { data, width, height } = context.getImageData(0, 0, sheet.width, sheet.height)
  return {
    width,
    height,
    lit: (x, y) => x >= 0 && y >= 0 && x < width && y < height && data[(y * width + x) * 4 + 3] >= LIT,
  }
}
