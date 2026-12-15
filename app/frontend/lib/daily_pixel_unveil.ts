export type Crop = { x: number; y: number; side: number }
export type Frame = { left: number; top: number; width: number; height: number }

export function squareCrop(width: number, height: number, anchor: number): Crop {
  const side = Math.min(width, height)
  return { x: Math.round((width - side) / 2), y: Math.round((height - side) * anchor), side }
}

export const LIFT_MS = 520
export const STEP_MS = 260
export const SETTLE_MS = 420
export const VICTORY_HOLD_MS = 900
