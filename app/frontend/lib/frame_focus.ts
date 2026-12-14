const CURRENT = "[aria-current]:not([aria-current='false'])"

export function switchGroup(control: Element | null, frameId: string): string | null {
  const switchLink = control?.closest<HTMLElement>("[data-turbo-frame]")
  if (switchLink?.dataset.turboFrame !== frameId) return null
  return switchLink.closest("nav")?.getAttribute("aria-label") ?? null
}

export function focusCurrent(root: ParentNode, group: string): HTMLElement | null {
  const navs = Array.from(root.querySelectorAll("nav")).filter((nav) => nav.getAttribute("aria-label") === group)
  for (const nav of navs) {
    const current = nav.querySelector<HTMLElement>(CURRENT)
    current?.focus({ preventScroll: true })
    if (current && document.activeElement === current) return current
  }
  return null
}
