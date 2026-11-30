import { callValue, type Percentiles } from "./deck_collection_order"
import type { CoverageCell } from "./deck_editor_answers"

export type CoverageRules = { gapBelow: number; goodFrom: number; manyAt: number }

const isRules = (value: unknown): value is CoverageRules => {
  const rules = value as Partial<CoverageRules> | null
  return (
    typeof rules === "object" &&
    rules !== null &&
    typeof rules.gapBelow === "number" &&
    typeof rules.goodFrom === "number" &&
    typeof rules.manyAt === "number"
  )
}

export const coverageRulesOf = (value: unknown): CoverageRules | null => (isRules(value) ? value : null)

export function coverageOfCards(
  calls: readonly string[],
  cards: readonly Percentiles[],
  rules: CoverageRules,
): CoverageCell[] {
  return calls.map((call) => {
    const strengths = cards.map((percentiles) => callValue(percentiles, call)).filter((value) => value !== null)
    const best = strengths.length ? Math.max(...strengths) : null
    return {
      call,
      best: best === null ? null : Math.min(Math.max(Math.round(best), 0), 99),
      gap: best === null || best < rules.gapBelow,
      many: strengths.filter((value) => value >= rules.goodFrom).length >= rules.manyAt,
    }
  })
}
