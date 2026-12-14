// Firefox lays out a frame's new content-visibility slots at zero height when they are inserted, so the page
// shrinks for an instant and the scroll is clamped before the slots take their size.
export function holdFrameHeightWhileRendering(root: Document = document): void {
  root.addEventListener("turbo:before-frame-render", (event) => {
    const frame = event.target
    if (!(frame instanceof HTMLElement) || frame.hasAttribute("autoscroll")) return

    const box = boxOf(frame)
    if (!box) return
    box.style.minHeight = `${box.getBoundingClientRect().height}px`
    frame.addEventListener(
      "turbo:frame-render",
      () => requestAnimationFrame(() => box.style.removeProperty("min-height")),
      {
        once: true,
      },
    )
  })
}

function boxOf(frame: HTMLElement): HTMLElement | null {
  return getComputedStyle(frame).display === "contents" ? frame.parentElement : frame
}
