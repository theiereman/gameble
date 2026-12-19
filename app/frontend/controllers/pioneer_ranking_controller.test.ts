// @vitest-environment happy-dom
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import ranking from "../../../test/frontend_fixtures/pioneer_ranking.html?raw"
import { mount, stopMounted } from "../test/mount"
import PioneerRankingController from "./pioneer_ranking_controller"

type Watch = (entries: Array<Pick<IntersectionObserverEntry, "isIntersecting" | "target">>) => void

const status = (): HTMLElement => document.getElementById("pioneer-ranking-status")!
const frameLoaded = (id: string): void => {
  document.getElementById(id)!.dispatchEvent(new Event("turbo:frame-load", { bubbles: true }))
}

describe("the viewer's place on the pioneer ranking", () => {
  let watch: Watch | undefined

  beforeEach(async () => {
    watch = undefined
    vi.stubGlobal(
      "IntersectionObserver",
      class {
        constructor(callback: Watch) {
          watch = callback
        }
        observe(): void {}
        unobserve(): void {}
        disconnect(): void {}
      },
    )
    Element.prototype.scrollIntoView = vi.fn()
    await mount(ranking, { "pioneer-ranking": PioneerRankingController })
  })

  afterEach(() => {
    stopMounted()
    vi.unstubAllGlobals()
  })

  const place = (): HTMLElement => document.querySelector(".pioneer-place")!
  const link = (): HTMLAnchorElement => document.querySelector(".pioneer-place__link")!
  const row = (): HTMLElement => document.getElementById("pioneer-ranking-me")!
  const pinned = (): boolean => place().classList.contains("pioneer-place--pinned")
  const rowSeen = (isIntersecting: boolean): void => watch?.([{ isIntersecting, target: row() }])

  it("pins the place while the viewer's row is off screen", () => {
    rowSeen(false)
    expect(pinned()).toBe(true)
    rowSeen(true)
    expect(pinned()).toBe(false)
  })

  it("keeps the place pinned while focus is inside it", () => {
    rowSeen(true)
    link().focus()
    expect(pinned()).toBe(true)
    document.getElementById("pioneer-ranking-search")!.focus()
    expect(pinned()).toBe(false)
  })

  it("pins the place when the viewer's row is on another page", async () => {
    row().remove()
    await Promise.resolve()
    expect(pinned()).toBe(true)
  })

  it("moves focus to the viewer's row on this page instead of loading it, from the pinned link and from the place tile", () => {
    for (const opener of [link(), document.querySelector<HTMLAnchorElement>("a.org-place")!]) {
      document.getElementById("pioneer-ranking-search")!.focus()
      const click = new MouseEvent("click", { bubbles: true, cancelable: true })
      opener.dispatchEvent(click)
      expect(click.defaultPrevented).toBe(true)
      expect(document.activeElement).toBe(row())
    }
    expect(row().scrollIntoView).toHaveBeenCalledWith({ block: "center" })
  })
})

describe("the pioneer ranking after a period switch or a streamed page", () => {
  beforeEach(async () => {
    vi.stubGlobal("requestAnimationFrame", (callback: FrameRequestCallback) => {
      callback(0)
      return 1
    })
    vi.stubGlobal(
      "IntersectionObserver",
      class {
        observe(): void {}
        unobserve(): void {}
        disconnect(): void {}
      },
    )
    vi.spyOn(history, "replaceState")
    await mount(ranking, { "pioneer-ranking": PioneerRankingController })
  })

  afterEach(() => {
    stopMounted()
    vi.unstubAllGlobals()
    vi.restoreAllMocks()
  })

  it("reads the new period in the status line once the switch reloads its frame", () => {
    frameLoaded("pioneer-ranking")

    expect(status().textContent).toBe("All seasons. Your place: #4, 1 discovery")
  })

  it("stays quiet when only the search results reload", () => {
    frameLoaded("pioneer-ranking-results")

    expect(status().textContent).toBe("")
  })

  it("moves the address to a streamed page", async () => {
    const marker = document.createElement("span")
    marker.dataset.pioneerRankingTarget = "address"
    marker.dataset.url = "/en/brotherhood/pioneers?page=2"
    document.querySelector("[data-controller=pioneer-ranking]")!.append(marker)
    await Promise.resolve()

    expect(history.replaceState).toHaveBeenCalledWith(history.state, "", "/en/brotherhood/pioneers?page=2")
  })
})
