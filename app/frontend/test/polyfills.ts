type Watcher = { observer: FiredIntersectionObserver; callback: IntersectionObserverCallback; targets: Set<Element> }

const watchers = new Set<Watcher>()

class FiredIntersectionObserver {
  readonly root = null
  readonly rootMargin = ""
  readonly thresholds = []
  private readonly watcher: Watcher

  constructor(callback: IntersectionObserverCallback) {
    this.watcher = { observer: this, callback, targets: new Set() }
    watchers.add(this.watcher)
  }

  observe(target: Element) {
    watchers.add(this.watcher)
    this.watcher.targets.add(target)
  }

  unobserve(target: Element) {
    this.watcher.targets.delete(target)
  }

  disconnect() {
    this.watcher.targets.clear()
    watchers.delete(this.watcher)
  }

  takeRecords() {
    return []
  }
}

// Fires the observers watching the target, as the browser would on scrolling it in or out of view.
export function intersect(target: Element, isIntersecting: boolean) {
  for (const { observer, callback, targets } of [...watchers]) {
    if (!targets.has(target)) continue
    const entry = { target, isIntersecting, intersectionRatio: isIntersecting ? 1 : 0 } as IntersectionObserverEntry
    callback([entry], observer as unknown as IntersectionObserver)
  }
}

export function installPolyfills() {
  watchers.clear()
  Object.defineProperty(window, "IntersectionObserver", {
    configurable: true,
    writable: true,
    value: FiredIntersectionObserver,
  })
  Object.defineProperty(window, "matchMedia", {
    configurable: true,
    writable: true,
    value: (query: string) => ({
      matches: false,
      media: query,
      onchange: null,
      addEventListener: () => {},
      removeEventListener: () => {},
      addListener: () => {},
      removeListener: () => {},
      dispatchEvent: () => false,
    }),
  })
  Element.prototype.scrollIntoView ??= function scrollIntoView() {}
  Element.prototype.getAnimations = () => []
  Element.prototype.animate = function animate() {
    return {
      finished: Promise.resolve(),
      cancel() {},
      finish() {},
      play() {},
      pause() {},
      addEventListener() {},
      removeEventListener() {},
    } as unknown as Animation
  }
  const popover = HTMLElement.prototype as Partial<Record<"showPopover" | "hidePopover" | "togglePopover", () => void>>
  popover.showPopover ??= function showPopover(this: HTMLElement) {
    this.setAttribute("data-popover-open", "")
  }
  popover.hidePopover ??= function hidePopover(this: HTMLElement) {
    this.removeAttribute("data-popover-open")
  }
  popover.togglePopover ??= function togglePopover(this: HTMLElement) {
    this.toggleAttribute("data-popover-open")
  }
}

export function stubGeometry(element: Element, rect: Partial<DOMRect>) {
  const full = { x: 0, y: 0, top: 0, left: 0, right: 0, bottom: 0, width: 0, height: 0, ...rect }
  element.getBoundingClientRect = () => ({ ...full, toJSON: () => full }) as DOMRect
}
