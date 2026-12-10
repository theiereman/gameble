// @vitest-environment happy-dom
import { Application, Controller } from "@hotwired/stimulus"
import { afterEach, describe, expect, it, vi } from "vitest"
import { connectControllersInLinearTime } from "./stimulus_outlets"
import { registerControllersWhenUsed } from "./lazy_controllers"
import { serverTemplate } from "./server_html"

const connected: string[] = []

class RootController extends Controller {
  static outlets = ["screen-leaf"]
  declare readonly screenLeafOutlets: Controller[]
  connect(): void {
    connected.push("root")
  }
  screenLeafOutletConnected(): void {
    connected.push("outlet")
  }
}

class LeafController extends Controller {
  connect(): void {
    connected.push("leaf")
  }
}

class OtherController extends Controller {
  connect(): void {
    connected.push("other")
  }
}

const tick = (): Promise<void> => new Promise((resolve) => setTimeout(resolve, 0))

describe("registerControllersWhenUsed", () => {
  let application: Application

  afterEach(() => {
    application.stop()
    document.body.replaceChildren()
    connected.length = 0
  })

  function start(html: string) {
    connectControllersInLinearTime()
    document.body.replaceChildren(serverTemplate(html).content)
    application = Application.start()
    const loadLeaf = vi.fn(async () => ({ default: LeafController }))
    const loadRoot = vi.fn(async () => ({ default: RootController }))
    const loadOther = vi.fn(async () => ({ default: OtherController }))
    const screens = registerControllersWhenUsed(
      application,
      {
        "../controllers/screen_leaf_controller.ts": loadLeaf,
        "../controllers/screen_controller.ts": loadRoot,
        "../controllers/other_controller.ts": loadOther,
      },
      ["screen", "other"],
    )
    return { screens, loadLeaf, loadRoot, loadOther }
  }

  const screen = `<div data-controller="screen" data-screen-screen-leaf-outlet=".leaf"></div>
    <div class="leaf" data-controller="screen-leaf"></div>`

  it("loads a screen's whole group once when the page already uses it, root last, and connects its outlets", async () => {
    const { screens, loadLeaf, loadRoot, loadOther } = start(screen)
    await screens.allLoaded()
    await tick()

    expect(loadRoot).toHaveBeenCalledTimes(1)
    expect(loadLeaf).toHaveBeenCalledTimes(1)
    expect(loadOther).not.toHaveBeenCalled()
    expect(connected).toEqual(["leaf", "outlet", "root"])
    const element = document.querySelector("[data-controller=screen]")!
    const root = application.getControllerForElementAndIdentifier(element, "screen") as RootController
    expect(root.screenLeafOutlets).toHaveLength(1)
  })

  it("loads nothing for a page that uses no lazy screen", async () => {
    const { screens, loadRoot, loadLeaf } = start(`<div data-controller="unrelated"></div>`)
    await screens.allLoaded()

    expect(loadRoot).not.toHaveBeenCalled()
    expect(loadLeaf).not.toHaveBeenCalled()
  })

  it("loads a screen that arrives later, as a Turbo visit or stream would insert it, and not twice", async () => {
    const { screens, loadRoot } = start("")
    document.body.append(serverTemplate(screen).content)
    await tick()
    await screens.allLoaded()
    document.body.append(serverTemplate(`<div data-controller="screen"></div>`).content)
    await tick()
    await screens.allLoaded()
    await tick()

    expect(loadRoot).toHaveBeenCalledTimes(1)
    expect(connected.filter((name) => name === "root")).toHaveLength(2)
  })

  it("loads the screen when an element is given its controller afterwards", async () => {
    const { screens, loadOther } = start(`<div id="late"></div>`)
    document.getElementById("late")!.setAttribute("data-controller", "other")
    await tick()
    await screens.allLoaded()
    await tick()

    expect(loadOther).toHaveBeenCalledTimes(1)
    expect(connected).toEqual(["other"])
  })
})
