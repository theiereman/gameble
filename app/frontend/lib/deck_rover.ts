import { columnsOf, nextIndex } from "./grid_keys"

// One tab stop for the collection's cards: the arrow keys move it, the card holding it takes the focus.
export function rove(entries: readonly HTMLElement[], target: HTMLElement | undefined): void {
  for (const entry of entries) entry.tabIndex = entry === target ? 0 : -1
}

export function roveKey(event: KeyboardEvent, entries: readonly HTMLElement[]): void {
  if (event.altKey || event.ctrlKey || event.metaKey || event.shiftKey) return
  const shown = entries.filter((entry) => !entry.hidden)
  const index = shown.indexOf(event.currentTarget as HTMLElement)
  const columns = columnsOf(shown.map((entry) => entry.getBoundingClientRect().top))
  const next = index === -1 ? null : nextIndex(event.key, index, shown.length, columns)
  if (next === null) return
  event.preventDefault()
  const target = shown[next]
  rove(entries, target)
  target?.focus()
}
