export type TurnFit = { pairs: number; all: number; trios: number; alone: number }

// What a turn's budget lets a deck do: the pairs and the trios of its cards whose costs fit together, and the cards
// that fit with no other.
export function turnFit(costs: readonly number[], budget: number): TurnFit {
  let pairs = 0
  let all = 0
  let trios = 0
  const fitsWithAnother = costs.map(() => false)
  costs.forEach((first, a) => {
    for (let b = a + 1; b < costs.length; b++) {
      const second = costs[b]!
      all++
      if (first + second <= budget) {
        pairs++
        fitsWithAnother[a] = true
        fitsWithAnother[b] = true
      }
      for (let c = b + 1; c < costs.length; c++) if (first + second + costs[c]! <= budget) trios++
    }
  })
  return { pairs, all, trios, alone: fitsWithAnother.filter((fits) => !fits).length }
}
