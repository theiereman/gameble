export const SET_OPTIONS_FRAME = "collection-set-options"
export const SET_KIND_FIELD = "set_kind"
export const SORT_FIELD = "sort"
export const PRICE_GROUP = "price"
export const PRICE_BOUNDS: readonly string[] = ["min_price", "max_price"]
export const DEFAULT_SORT = ""
export const RESULTS_FRAME = "collection-results"
export const RESULTS_STATUS = "collection-results-status"
export const SEARCH_PAUSE_MS = 250

export interface ChipGroup {
  name: string
  checked: readonly string[]
  fallback?: string
}

export type GroupCounts = ReadonlyMap<string, number>

export function chipsOn({ checked, fallback }: ChipGroup): number {
  if (fallback !== undefined && checked.length === 1 && checked[0] === fallback) return 0
  return checked.length
}

export function countsByGroup(groups: readonly ChipGroup[]): GroupCounts {
  const counts = new Map<string, number>()
  for (const group of groups) counts.set(group.name, (counts.get(group.name) ?? 0) + chipsOn(group))
  return counts
}

export function priceGroup(sort: string, minimum: string, maximum: string): ChipGroup {
  const bounds = [minimum, maximum].filter((value) => value.trim() !== "")
  return { name: PRICE_GROUP, checked: sort === DEFAULT_SORT ? bounds : [sort, ...bounds] }
}

export function countOf(counts: GroupCounts, names: readonly string[]): number {
  return names.reduce((sum, name) => sum + (counts.get(name) ?? 0), 0)
}

export function totalOf(counts: GroupCounts): number {
  return countOf(counts, Array.from(counts.keys()))
}

export function groupNames(list: string | undefined): string[] {
  return (list ?? "").split(" ").filter((name) => name !== "")
}

export type Reload = "grid" | "sets" | "none"

export function reloadOnChange(field: { type: string; name: string }): Reload {
  if (field.type === "checkbox") return "grid"
  if (field.type === "radio" && field.name === SET_KIND_FIELD) return "sets"
  if (field.type === "radio" && field.name === SORT_FIELD) return "grid"
  if (PRICE_BOUNDS.includes(field.name) || field.type === "range") return "grid"
  return "none"
}

export function reloadsSets(submitter: { dataset: DOMStringMap } | null | undefined): boolean {
  return submitter?.dataset.turboFrame === SET_OPTIONS_FRAME
}

export interface FrameSubmitter {
  type: string
  readonly dataset: DOMStringMap
  remove(): void
}

export interface FrameForm<S extends FrameSubmitter> {
  append(submitter: S): void
  requestSubmit(submitter: S): void
}

export function submitToFrame<S extends FrameSubmitter>(
  form: FrameForm<NoInfer<S>>,
  submitter: S,
  frame: string,
): void {
  submitter.type = "submit"
  submitter.dataset.turboFrame = frame
  form.append(submitter)
  try {
    form.requestSubmit(submitter)
  } finally {
    submitter.remove()
  }
}

export const SEARCH_FIELD = "q"
export const STATE_FIELD = "state[]"
export const SET_QUERY_FIELD = "set_q"
const LIST_SUFFIX = "[]"

export type ClearScope = "all" | "query"

export const clearScopeOf = (asked: string | undefined): ClearScope => (asked === "query" ? "query" : "all")

export type Cleared = { value: string } | { checked: boolean } | "removed" | null

export interface ClearDefaults {
  state: string
  setKind: string | undefined
}

export const isHiddenList = (field: { type: string; name: string }): boolean =>
  field.type === "hidden" && field.name.endsWith(LIST_SUFFIX)

export function clearedField(
  field: { type: string; name: string; value: string },
  scope: ClearScope,
  defaults: ClearDefaults,
): Cleared {
  if (field.name === SEARCH_FIELD) return { value: "" }
  if (scope === "query") return null
  if (PRICE_BOUNDS.includes(field.name) || field.name === SET_QUERY_FIELD) return { value: "" }
  if (field.type === "checkbox") return { checked: field.name === STATE_FIELD && field.value === defaults.state }
  if (field.type === "radio" && field.name === SORT_FIELD) return { checked: field.value === DEFAULT_SORT }
  if (field.type === "radio" && field.name === SET_KIND_FIELD) return { checked: field.value === defaults.setKind }
  if (isHiddenList(field)) return "removed"
  return null
}

export function clearedAddress(href: string, currentSort: string | undefined): string {
  if (currentSort === undefined) return href
  const address = new URL(href)
  if (currentSort === "") address.searchParams.delete(SORT_FIELD)
  else address.searchParams.set(SORT_FIELD, currentSort)
  return address.toString()
}
