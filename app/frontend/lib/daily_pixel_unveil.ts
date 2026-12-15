export type Crop = { x: number; y: number; side: number }

export function squareCrop(width: number, height: number, anchor: number): Crop {
  const side = Math.min(width, height)
  return { x: Math.round((width - side) / 2), y: Math.round((height - side) * anchor), side }
}

export const STEP_MS = 240
export const SETTLE_MS = 420
export const VICTORY_HOLD_MS = 900
