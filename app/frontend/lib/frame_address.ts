import "./turbo"

// Not data-turbo-action: Hotwire Native turns a frame visit with an action into a new native screen.
export function takeFrameAddress(frame: Element): void {
  const source = frame.getAttribute("src")
  if (!source) return
  const location = new URL(source, document.baseURI)
  const { history, view } = window.Turbo.session
  history.replace(location, history.restorationIdentifier)
  view.lastRenderedLocation = location
}
