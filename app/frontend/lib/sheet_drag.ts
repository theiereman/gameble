export const DISMISS_DISTANCE = 96

const HANDLE = ".modal__handle"
const BAR = `${HANDLE}, .modal__head`
const CLOSE = ".modal__close"
const CONTROL = "a, button, input, select, textarea"

const DRAG_PROPERTY = "--sheet-drag"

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

export function pullSheet(sheet: HTMLElement, offset: number): void {
  sheet.style.setProperty(DRAG_PROPERTY, `${offset}px`)
}

export function putSheetBack(sheet: HTMLElement): void {
  sheet.style.removeProperty(DRAG_PROPERTY)
}

// The sheet goes on down from where it is and closes once out of the screen. One that asks before closing comes back up.
export function slideOut(sheet: HTMLDialogElement, close: () => void): void {
  if ("leaving" in sheet.dataset) return
  sheet.dataset.leaving = ""
  sheet.style.setProperty(DRAG_PROPERTY, "100%")

  const end = (): void => {
    if (sheet.open) close()
    delete sheet.dataset.leaving
    putSheetBack(sheet)
  }
  const slide = slideOf(sheet)
  if (slide) void slide.finished.then(end, end)
  else end()
}

function slideOf(sheet: HTMLElement): Animation | undefined {
  return sheet
    .getAnimations?.()
    .find((animation) => "transitionProperty" in animation && animation.transitionProperty === "translate")
}
