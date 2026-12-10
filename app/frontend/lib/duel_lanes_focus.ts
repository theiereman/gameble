let focusAcrossBoards: { token: string; key: string } | null = null

export function rememberFocus(board: HTMLElement | null, token: string): void {
  const focused = document.activeElement as HTMLElement | null
  if (!focused || !board?.contains(focused)) return
  focusAcrossBoards = { token, key: focused.closest<HTMLElement>("[data-focus-key]")?.dataset.focusKey ?? "" }
}

export function restoreFocus(board: HTMLElement, token: string, shown: HTMLElement[]): void {
  if (focusAcrossBoards?.token !== token) return
  const key = focusAcrossBoards.key
  focusAcrossBoards = null
  focusFirst(board, `[data-focus-key="${key}"]`, shown)
}

// The card wherever it stands on the board now, which after a pushed board may be another place than where it was.
export function focusCard(board: HTMLElement, cardKey: string, shown: HTMLElement[]): void {
  focusFirst(board, `[data-card-key="${cardKey}"]`, shown)
}

function focusFirst(board: HTMLElement, selector: string, shown: HTMLElement[]): void {
  const kept = Array.from(board.querySelectorAll<HTMLElement>(selector)).find(
    (element) => !element.hidden && !element.closest("[hidden]"),
  )
  const fallback = kept ?? shown[0] ?? board.querySelector<HTMLElement>("[data-focus-key='reveal']")
  fallback?.focus()
}
