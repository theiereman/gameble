export const WINDOW_MS = 6 * 60 * 60 * 1000
export const MAX_JITTER_MS = 30 * 1000
// The hub shows no note under this width.
export const SHOWN_FROM = "(min-width: 720px)"

export function nextWindowStart(now: number): number {
  return (Math.floor(now / WINDOW_MS) + 1) * WINDOW_MS
}

// Players do not all ask for the new note on the same second.
export function refreshDelay(now: number, random: number): number {
  return nextWindowStart(now) - now + Math.floor(random * MAX_JITTER_MS)
}
