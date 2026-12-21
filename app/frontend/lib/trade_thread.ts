const BOTTOM_SLACK = 24

export function isAtBottom(list: Pick<HTMLElement, "scrollHeight" | "scrollTop" | "clientHeight">): boolean {
  return list.scrollHeight - list.scrollTop - list.clientHeight <= BOTTOM_SLACK
}

export function isSendShortcut(event: Pick<KeyboardEvent, "key" | "ctrlKey" | "metaKey">): boolean {
  return event.key === "Enter" && (event.ctrlKey || event.metaKey)
}

export function isShown(element: Element): boolean {
  return element.getClientRects().length > 0
}
