export type Pick = { index: number; slot: number; cost: number }

export type Plan = { energy: number; most: number; picks: Pick[] }

export type Refusal = "closed" | "taken" | "too_expensive" | "full"

export function planFor(energy: number, most: number): Plan {
  return { energy, most, picks: [] }
}

export function spent(plan: Plan): number {
  return plan.picks.reduce((sum, pick) => sum + pick.cost, 0)
}

export function energyLeft(plan: Plan): number {
  return plan.energy - spent(plan)
}

export function slotOf(plan: Plan, index: number): number | undefined {
  return plan.picks.find((pick) => pick.index === index)?.slot
}

export function cardOn(plan: Plan, slot: number): number | undefined {
  return plan.picks.find((pick) => pick.slot === slot)?.index
}

export function unplace(plan: Plan, index: number): Plan {
  return { ...plan, picks: plan.picks.filter((pick) => pick.index !== index) }
}

export function refusal(plan: Plan, pick: Pick, open: ReadonlySet<number>): Refusal | null {
  const rest = unplace(plan, pick.index)
  if (!open.has(pick.slot)) return "closed"
  if (cardOn(rest, pick.slot) !== undefined) return "taken"
  if (rest.picks.length >= rest.most) return "full"
  if (pick.cost > energyLeft(rest)) return "too_expensive"
  return null
}

export function place(plan: Plan, pick: Pick, open: ReadonlySet<number>): Plan {
  if (refusal(plan, pick, open)) return plan
  const rest = unplace(plan, pick.index)
  return { ...rest, picks: [...rest.picks, pick] }
}

export function affordable(plan: Plan, cost: number, index: number): boolean {
  return cost <= energyLeft(unplace(plan, index))
}

export function canStillPlay(plan: Plan, hand: Omit<Pick, "slot">[], open: ReadonlySet<number>): boolean {
  return hand.some(
    (card) =>
      slotOf(plan, card.index) === undefined &&
      [...open].some((slot) => refusal(plan, { ...card, slot }, open) === null),
  )
}
