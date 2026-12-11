export const isRangeAtBound = (field: HTMLInputElement): boolean =>
  field.value === (field.name.startsWith("min_") ? field.min : field.max)

export function resetRange(field: HTMLInputElement): void {
  field.value = field.name.startsWith("min_") ? field.min : field.max
  field.dispatchEvent(new Event("input", { bubbles: true }))
}

export function stopAtOtherThumb(low: HTMLInputElement, high: HTMLInputElement, moved: EventTarget | null): void {
  if (Number(low.value) <= Number(high.value)) return
  if (moved === low) low.value = high.value
  else high.value = low.value
}

// Where each thumb stands, from 0 to 1. Past the middle the low thumb goes on top, so that two thumbs met at the
// upper end can still part.
export function spanOf(low: HTMLInputElement, high: HTMLInputElement): { from: number; to: number; lowOnTop: boolean } {
  const least = Number(low.min)
  const share = (field: HTMLInputElement): number => (Number(field.value) - least) / (Number(low.max) - least)
  return { from: share(low), to: share(high), lowOnTop: share(low) > 0.5 }
}
