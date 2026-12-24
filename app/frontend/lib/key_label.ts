import { motionReduced } from "./motion"

export type Roll = Readonly<{ start: number; end: number; leaving: string; arriving: string }>

const STILL_COLUMN = "\u00a0"

export function rollBetween(former: string, next: string): Roll {
  if (former.length !== next.length) return { start: 0, end: next.length, leaving: former, arriving: next }

  let start = 0
  while (start < next.length && former[start] === next[start]) start++
  let end = next.length
  while (end > start && former[end - 1] === next[end - 1]) end--
  return { start, end, leaving: onlyColumns(former, start, end), arriving: onlyColumns(next, start, end) }
}

export function writeKeyLabel(button: Element | null, text: string): void {
  const words = button?.querySelector<HTMLElement>(".key-label__words")
  const label = words?.parentElement
  if (!words || !label) return

  const former = words.textContent ?? ""
  if (former === text) return
  words.textContent = text
  settle(label)
  if (former !== "" && !motionReduced()) roll(label, words, rollBetween(former, text), text.length)
}

function roll(label: HTMLElement, words: HTMLElement, { start, end, leaving, arriving }: Roll, length: number): void {
  words.style.setProperty("--roll-start", String(start))
  words.style.setProperty("--roll-end", String(end))
  words.style.setProperty("--roll-length", String(length))
  void label.offsetWidth
  label.dataset.arriving = arriving
  label.dataset.leaving = leaving
  label.addEventListener("animationend", () => settle(label), { once: true })
}

function settle(label: HTMLElement): void {
  delete label.dataset.leaving
  delete label.dataset.arriving
}

function onlyColumns(text: string, start: number, end: number): string {
  return STILL_COLUMN.repeat(start) + text.slice(start, end) + STILL_COLUMN.repeat(text.length - end)
}
