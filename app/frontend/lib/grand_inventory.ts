export const SCREEN_FRAME = "grand-inventory"

export type Pending = "scope" | null

export type AfterLoad = "announce" | "none"

export function afterLoad(pending: Pending): AfterLoad {
  return pending === "scope" ? "announce" : "none"
}

export function pressed<T>(chips: readonly T[], chosen: T | null | undefined): boolean[] {
  if (chosen === null || chosen === undefined || !chips.includes(chosen)) return chips.map(() => false)
  return chips.map((chip) => chip === chosen)
}
