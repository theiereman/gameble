export type Box = { left: number; top: number; width: number; height: number }

type Size = { width: number; height: number }

const GAP = 12
const COVERS_WHAT_IT_POINTS_AT = 10

function overlap(one: Box, other: Box): number {
  const width = Math.min(one.left + one.width, other.left + other.width) - Math.max(one.left, other.left)
  const height = Math.min(one.top + one.height, other.top + other.height) - Math.max(one.top, other.top)
  return Math.max(width, 0) * Math.max(height, 0)
}

function covered(box: Box, others: Box[]): number {
  return others.reduce((sum, other) => sum + overlap(box, other), 0)
}

function within(box: Box, frame: Box): Box {
  const clamp = (at: number, from: number, room: number) => Math.max(from, Math.min(at, from + Math.max(room, 0)))
  return {
    ...box,
    left: clamp(box.left, frame.left, frame.width - box.width),
    top: clamp(box.top, frame.top, frame.height - box.height),
  }
}

function around(target: Box, bubble: Size): Box[] {
  const left = target.left + (target.width - bubble.width) / 2
  const top = target.top + (target.height - bubble.height) / 2
  return [
    { ...bubble, left, top: target.top - bubble.height - GAP },
    { ...bubble, left, top: target.top + target.height + GAP },
    { ...bubble, left: target.left + target.width + GAP, top },
    { ...bubble, left: target.left - bubble.width - GAP, top },
  ]
}

// Where a bubble goes beside what it points at: inside the frame, over none of the targets if it can, then over as little
// as possible of what should stay in sight.
export function placeBubble(bubble: Size, targets: Box[], frame: Box, inSight: Box[] = []): Box {
  const spots = targets.flatMap((target) => around(target, bubble)).map((spot) => within(spot, frame))
  const cost = (spot: Box) => covered(spot, targets) * COVERS_WHAT_IT_POINTS_AT + covered(spot, inSight)
  return spots.reduce(
    (best, spot) => (cost(spot) < cost(best) ? spot : best),
    spots[0] ?? within({ ...bubble, left: frame.left, top: frame.top }, frame),
  )
}
