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
  const kept = board.querySelector<HTMLElement>(`[data-focus-key="${key}"]`)
  if (kept && !kept.hidden && !kept.closest("[hidden]")) return kept.focus()
  const fallback = shown[0] ?? board.querySelector<HTMLElement>("[data-focus-key='reveal']")
  fallback?.focus()
}
