// @vitest-environment happy-dom
import { describe, expect, it } from "vitest"
import { focusCurrent, switchGroup } from "./frame_focus"
import { serverTemplate } from "./server_html"

const markup = () => {
  document.body.replaceChildren(
    serverTemplate(`
    <turbo-frame id="feed-screen">
      <nav aria-label="Whose events">
        <a href="/feed" data-turbo-frame="feed-screen" aria-current="true"><span>All</span></a>
        <a href="/feed?tab=friends" data-turbo-frame="feed-screen">Friends</a>
      </nav>
      <nav aria-label="Filter by type">
        <a href="/feed?filter=pulls" data-turbo-frame="feed-screen" aria-current="false">Pulls</a>
        <a href="/feed?filter=sales" data-turbo-frame="feed-screen" aria-current="true">Sales</a>
      </nav>
      <a href="/elsewhere">Elsewhere</a>
    </turbo-frame>`).content,
  )
  return document.getElementById("feed-screen")!
}

describe("a frame's switch groups", () => {
  it("names the group of a switch of this frame, from inside the switch too", () => {
    const frame = markup()
    expect(switchGroup(frame.querySelector("nav span"), "feed-screen")).toBe("Whose events")
    expect(switchGroup(frame.querySelector("a[href*=pulls]"), "feed-screen")).toBe("Filter by type")
  })

  it("names no group for a link that leaves the frame or a switch of another frame", () => {
    const frame = markup()
    expect(switchGroup(frame.querySelector("a[href='/elsewhere']"), "feed-screen")).toBeNull()
    expect(switchGroup(frame.querySelector("nav a"), "other-frame")).toBeNull()
    expect(switchGroup(null, "feed-screen")).toBeNull()
  })

  it("focuses the current control of the named group", () => {
    const frame = markup()
    expect(focusCurrent(frame, "Filter by type")?.textContent).toBe("Sales")
    expect(document.activeElement?.textContent).toBe("Sales")
    expect(focusCurrent(frame, "Nowhere")).toBeNull()
  })

  it("takes a form of pressed buttons for a group, the pressed one for its current control", () => {
    document.body.replaceChildren(
      serverTemplate(`
      <turbo-frame id="sets-screen">
        <form role="group" aria-label="Seasons" data-turbo-frame="sets-screen">
          <button aria-pressed="false">All</button>
          <button aria-pressed="true">This week</button>
        </form>
      </turbo-frame>`).content,
    )
    const frame = document.getElementById("sets-screen")!
    expect(switchGroup(frame.querySelector("button"), "sets-screen")).toBe("Seasons")
    expect(focusCurrent(frame, "Seasons")?.textContent).toBe("This week")
  })
})
