// The flight onto the phone's pile as its author drew it: each
// curve joins its points with cubic béziers, from [ms, %] to [ms, %], through
// the handles on each side.
type Handle = readonly [ms: number, percent: number]
type Point = Readonly<{ at: Handle; before?: Handle; after?: Handle }>
type Curve = readonly Point[]

export type FlightCurves = Readonly<{
  height: Curve
  advance: Curve
  size: Curve
  squash: Curve
  turn: Curve
}>

export const PILE_CURVES: FlightCurves = {
  height: [
    { at: [0, 0], after: [63.64, 95.92] },
    { at: [378, -3.42], before: [-9.53, 4.35] },
    { at: [492, 4.79], before: [-47.88, 0], after: [45.36, 0] },
    { at: [600, 0], before: [-45.36, 0] },
  ],
  advance: [
    { at: [0, 0], after: [108, 132.38] },
    { at: [378, 100], before: [-137.81, -2.99] },
  ],
  size: [
    { at: [0, 59.86], after: [106.23, 80.54] },
    { at: [378, 100], before: [-215.88, -42.31] },
  ],
  squash: [
    { at: [0, 100], after: [82.5, 0] },
    { at: [275, 100], before: [-165, 0], after: [46.35, 0] },
    { at: [378, 88], before: [-30.9, 4.8] },
    { at: [492, 106], before: [-47.88, 0], after: [45.36, 0] },
    { at: [600, 100], before: [-45.36, 0] },
  ],
  turn: [
    { at: [0, 0], after: [82.5, 70] },
    { at: [275, 100], before: [-165, 0], after: [46.35, 0] },
    { at: [378, -35], before: [-30.9, 54] },
    { at: [492, 15], before: [-47.88, 0], after: [45.36, 0] },
    { at: [600, 0], before: [-45.36, 0] },
  ],
}

const NONE: Handle = [0, 0]
const HALVINGS = 24

const bezier = (from: number, leaving: number, arriving: number, to: number, u: number) => {
  const v = 1 - u
  return v ** 3 * from + 3 * v * v * u * leaving + 3 * v * u * u * arriving + u ** 3 * to
}

function alongSegment(from: Point, to: Point, ms: number): number {
  const [leaving, arriving] = [from.after ?? NONE, to.before ?? NONE]
  const axis = (index: 0 | 1, u: number) =>
    bezier(from.at[index], from.at[index] + leaving[index], to.at[index] + arriving[index], to.at[index], u)
  let low = 0
  let high = 1
  for (let step = 0; step < HALVINGS; step++) {
    const middle = (low + high) / 2
    if (axis(0, middle) < ms) low = middle
    else high = middle
  }
  return axis(1, (low + high) / 2)
}

// The curve's value at that time, as a share: it holds its last point past its end.
export function valueAt(curve: Curve, ms: number): number {
  const next = curve.findIndex((point) => point.at[0] > ms)
  if (next === -1) return curve[curve.length - 1].at[1] / 100
  if (next === 0) return curve[0].at[1] / 100
  return alongSegment(curve[next - 1], curve[next], ms) / 100
}

const endOf = (curve: Curve) => curve[curve.length - 1].at[0]

export const flightLength = (curves: FlightCurves) => Math.max(...Object.values(curves).map(endOf))

const SAMPLE_EVERY = 8

// The times to draw: evenly spread, plus every point, so a sharp corner stays sharp.
export function flightTimes(curves: FlightCurves): number[] {
  const length = flightLength(curves)
  const even = Array.from({ length: Math.ceil(length / SAMPLE_EVERY) }, (_, index) => index * SAMPLE_EVERY)
  const corners = Object.values(curves).flatMap((curve: Curve) => curve.map((point) => point.at[0]))
  return [...new Set([...even, ...corners])].sort((a, b) => a - b)
}
