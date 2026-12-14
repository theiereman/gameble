const CURRENT = "[aria-current]:not([aria-current='false']), [aria-pressed='true']"
const GROUP = "nav, [role=group]"

export function switchGroup(control: Element | null, frameId: string): string | null {
  const switchLink = control?.closest<HTMLElement>("[data-turbo-frame]")
  if (switchLink?.dataset.turboFrame !== frameId) return null
  return switchLink.closest(GROUP)?.getAttribute("aria-label") ?? null
}

export function focusCurrent(root: ParentNode, group: string): HTMLElement | null {
  const groups = Array.from(root.querySelectorAll(GROUP)).filter((node) => node.getAttribute("aria-label") === group)
  for (const node of groups) {
    const current = node.querySelector<HTMLElement>(CURRENT)
    current?.focus({ preventScroll: true })
    if (current && document.activeElement === current) return current
  }
  return null
}
