export const WINDOW_MS = 6 * 60 * 60 * 1000
export const MAX_JITTER_MS = 30 * 1000
export const LONG_ABSENCE_MS = 10 * 60 * 1000
export const TYPING_MS = 1600
export const BREAK_MS = 500
export const JOLT_MS = 500
export const SHOWN_KEY = "gameble:direction-screen:shown"

export function nextWindowStart(now: number): number {
  return (Math.floor(now / WINDOW_MS) + 1) * WINDOW_MS
}

// Players do not all ask for the new message on the same second.
export function refreshDelay(now: number, random: number): number {
  return nextWindowStart(now) - now + Math.floor(random * MAX_JITTER_MS)
}

export function returnedAfterLongAbsence(hiddenFor: number): boolean {
  return hiddenFor > LONG_ABSENCE_MS
}

export type Reveal = { lines: number; fraction: number }

// The text is revealed line by line: whole lines, then a share of the next one.
export function reveal(progress: number, lineCount: number): Reveal {
  const reached = Math.min(Math.max(progress, 0), 1) * lineCount
  const lines = Math.floor(reached)
  return lines >= lineCount ? { lines: lineCount, fraction: 0 } : { lines, fraction: reached - lines }
}
