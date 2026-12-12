export const isRangeAtBound = (field: HTMLInputElement): boolean =>
  field.value === (field.name.startsWith("min_") ? field.min : field.max)

export function resetRange(field: HTMLInputElement): void {
  field.value = field.name.startsWith("min_") ? field.min : field.max
  field.dispatchEvent(new Event("input", { bubbles: true }))
}

// The thumbs may cross while one is dragged, so that thumbs met anywhere still part either way. Once released, the
// lower value goes back to the minimum field; the focus follows the value.
export function orderThumbs(low: HTMLInputElement, high: HTMLInputElement): void {
  if (Number(low.value) <= Number(high.value)) return
  const focused = document.activeElement
  ;[low.value, high.value] = [high.value, low.value]
  if (focused === low) high.focus()
  else if (focused === high) low.focus()
}

// The values the thumbs stand for, whichever of the two holds the lower one.
export const valuesOf = (low: HTMLInputElement, high: HTMLInputElement): [number, number] => {
  const [first, second] = [Number(low.value), Number(high.value)]
  return first <= second ? [first, second] : [second, first]
}

// Where the chosen span starts and ends, from 0 to 1.
export function spanOf(low: HTMLInputElement, high: HTMLInputElement): { from: number; to: number } {
  const least = Number(low.min)
  const share = (value: number): number => (value - least) / (Number(low.max) - least)
  const [from, to] = valuesOf(low, high)
  return { from: share(from), to: share(to) }
}
