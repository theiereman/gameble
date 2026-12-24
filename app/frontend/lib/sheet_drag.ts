export const DISMISS_DISTANCE = 96

const HANDLE = ".modal__handle"
const BAR = `${HANDLE}, .modal__head`
const CLOSE = ".modal__close"
const CONTROL = "a, button, input, select, textarea"

export type HeldSheet = { sheet: HTMLDialogElement; close: HTMLElement }

export function dragOffset(startY: number, currentY: number): number {
  return Math.max(0, currentY - startY)
}

export function dismisses(offset: number, sheetHeight: number): boolean {
  return offset > 0 && offset >= Math.min(DISMISS_DISTANCE, sheetHeight / 3)
}

// The sheet held by its bar, unless the finger is on one of the bar's controls or the window has no handle or no way to close.
export function heldSheet(target: EventTarget | null): HeldSheet | null {
  if (!(target instanceof Element) || target.closest(CONTROL) || !target.closest(BAR)) return null
  const sheet = target.closest<HTMLDialogElement>("dialog[open]")
  const close = sheet?.querySelector<HTMLElement>(CLOSE)
  return sheet?.querySelector(HANDLE) && close ? { sheet, close } : null
}
