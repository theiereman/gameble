const BOTTOM_SLACK = 24

export function isAtBottom(list: Pick<HTMLElement, "scrollHeight" | "scrollTop" | "clientHeight">): boolean {
  return list.scrollHeight - list.scrollTop - list.clientHeight <= BOTTOM_SLACK
}

export function isSendShortcut(event: Pick<KeyboardEvent, "key" | "ctrlKey" | "metaKey">): boolean {
  return event.key === "Enter" && (event.ctrlKey || event.metaKey)
}

const BURST_GAP_MS = 5000

export function startsBurst(lastArrivalAt: number | undefined, now: number): boolean {
  return lastArrivalAt === undefined || now - lastArrivalAt >= BURST_GAP_MS
}

export function fillTemplate(template: string, values: Record<string, string | number>): string {
  return template.replace(/%\{(\w+)\}/g, (whole, key: string) => (key in values ? String(values[key]) : whole))
}

export function isShown(element: Element): boolean {
  return element.getClientRects().length > 0
}
