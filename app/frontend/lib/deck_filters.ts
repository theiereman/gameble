import { costOf, type Formation, type Rules } from "./deck_editor"
import { isRangeAtBound, resetRange } from "./range_slider"

// The dearest card the deck can take: what is left, plus what the replaced card frees. A deck already over the budget
// also takes any card cheaper than the one it replaces.
export function creditsFor(formation: Formation, rules: Rules, replacing: number | null): number {
  const held = replacing === null ? undefined : formation[replacing]
  const left = rules.budget - costOf(formation)
  return held ? Math.max(left + held.cost, held.cost - 1) : left
}

// A click on these acts on the chosen card or only changes what the list shows, so the choice stands.
export const keepsSelection = (target: Node): boolean =>
  target instanceof Element &&
  target.closest(".deck-place, .deck-entry__button, .deck-filters, .deck-collection__head, .list-more") !== null

const entryOf = (root: ParentNode, ref: string): HTMLElement | null =>
  Array.from(root.querySelectorAll<HTMLElement>(".deck-entry__button")).find((entry) => entry.dataset.ref === ref) ??
  root.querySelector<HTMLElement>(".deck-entry__button")

// The reload replaces the card that holds the focus: its successor in the new list takes it back.
function submitKeepingFocus(form: HTMLFormElement): void {
  const ref = document.activeElement?.closest<HTMLElement>(".deck-entry__button")?.dataset.ref
  if (ref)
    document.addEventListener("turbo:frame-load", (event) => entryOf(event.target as Element, ref)?.focus(), {
      once: true,
    })
  form.requestSubmit()
}

// Keeps the credits the list is filtered by in step with the deck. A drag in progress holds a card of the list, which a
// reload would take from under the pointer: the credits are written once it is dropped.
export function followCredits(field: HTMLInputElement, credits: number): void {
  if (field.value === String(credits) || document.querySelector(".deck-drag-ghost")) return
  field.value = String(credits)
  const form = field.form
  if (!form?.querySelector<HTMLInputElement>('input[name="fits"]')?.checked) return
  queueMicrotask(() => submitKeepingFocus(form))
}

export function clearFilters(form: HTMLFormElement): void {
  const boxes = Array.from(form.querySelectorAll<HTMLInputElement>('input[type="checkbox"]'))
  for (const box of boxes) box.checked = false
  for (const field of form.querySelectorAll<HTMLInputElement>('input[type="range"]')) resetRange(field)
  boxes[0]?.dispatchEvent(new Event("change", { bubbles: true }))
  form.querySelector<HTMLElement>(".filter-row__pastille")?.focus()
}

const rangesOf = (group: ParentNode): HTMLInputElement[] =>
  Array.from(group.querySelectorAll<HTMLInputElement>('input[type="range"]'))

export const valuesMoved = (group: ParentNode): boolean => rangesOf(group).some((field) => !isRangeAtBound(field))

// Puts every value slider back to its bounds and reloads the list once; the focus stays in the sheet, on the first one.
export function resetValues(group: ParentNode): void {
  const ranges = rangesOf(group)
  for (const field of ranges) resetRange(field)
  ranges.at(-1)?.dispatchEvent(new Event("change", { bubbles: true }))
  ranges[0]?.focus()
}
