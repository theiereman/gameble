export type Crop = { x: number; y: number; side: number }
export type Frame = { left: number; top: number; size: number }

export function squareCrop(width: number, height: number, anchor: number): Crop {
  const side = Math.min(width, height)
  return { x: Math.round((width - side) / 2), y: Math.round((height - side) * anchor), side }
}

const LIFTED_SHARE = 0.78
const LIFTED_MAX = 560

export function liftedFrame(width: number, height: number): Frame {
  const size = Math.round(Math.min(LIFTED_MAX, Math.min(width, height) * LIFTED_SHARE))
  return { left: Math.round((width - size) / 2), top: Math.round((height - size) / 2), size }
}

export const LIFT_MS = 520
export const STEP_MS = 260
export const SETTLE_MS = 420
export const VICTORY_HOLD_MS = 900
