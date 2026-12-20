import { liveRefreshHeld } from "./live_refresh_hold"

const UNSENT_FIELDS =
  "input:not([type=hidden]):not([readonly]):not([data-turbo-permanent]), textarea:not([readonly]):not([data-turbo-permanent]):not([data-keeps-draft])"

export function dialogOpen(doc: ParentNode = document): boolean {
  return doc.querySelector("dialog[open]") !== null
}

export function unsentText(root: ParentNode): boolean {
  const fields = root.querySelectorAll<HTMLInputElement | HTMLTextAreaElement>(UNSENT_FIELDS)
  return Array.from(fields).some((field) => field.value !== field.defaultValue)
}

export function holdingUnsavedState(root: ParentNode, doc: ParentNode = document): boolean {
  return dialogOpen(doc) || unsentText(root) || liveRefreshHeld(root)
}
