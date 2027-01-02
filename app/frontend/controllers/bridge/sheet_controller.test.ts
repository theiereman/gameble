import { BridgeComponent } from "@hotwired/hotwire-native-bridge"
import { beforeEach, expect, it, vi } from "vitest"
import { dispatchGameble } from "../../lib/events"
import { mount } from "../../test/mount"
import SheetController from "./sheet_controller"

let sent: string[]

beforeEach(() => {
  sent = []
  vi.spyOn(BridgeComponent, "shouldLoad", "get").mockReturnValue(true)
  vi.spyOn(BridgeComponent.prototype, "send").mockImplementation((event: string) => void sent.push(event))
})

const openAndCloseASheet = () => [true, false].forEach((shown) => dispatchGameble("gameble:sheet-shown", { shown }))

it("puts the app's tabs away while a sheet is open", async () => {
  await mount('<div data-controller="bridge--sheet"></div>', { "bridge--sheet": SheetController })
  openAndCloseASheet()
  expect(sent).toEqual(["shown", "hidden"])
})

it("keeps them away for the whole of a screen without tabs, until it is left", async () => {
  await mount('<div data-controller="bridge--sheet" data-bridge--sheet-tabs-away-value="true"></div>', {
    "bridge--sheet": SheetController,
  })
  openAndCloseASheet()
  expect(sent).toEqual(["shown", "shown", "shown"])

  document.querySelector("[data-controller]")!.remove()
  await vi.waitFor(() => expect(sent.at(-1)).toBe("hidden"))
})
