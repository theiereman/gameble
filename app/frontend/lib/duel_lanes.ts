export type LaneCardPlace = { rank: number; count: number }

export function laneCardPlaces(count: number): LaneCardPlace[] {
  return Array.from({ length: count }, (_, index) => ({ rank: index + 1, count }))
}
