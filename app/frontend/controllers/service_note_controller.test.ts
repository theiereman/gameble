// @vitest-environment happy-dom
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import noteHtml from "../../../test/frontend_fixtures/service_note.html?raw"
import { useFakeTimers } from "../test/fake_timers"
import { fakeTurbo } from "../test/fake_turbo"
import { mount, stopMounted } from "../test/mount"
import ServiceNoteController from "./service_note_controller"

const note = (): HTMLElement => document.querySelector("#direction-communication")!
const toggle = (): HTMLButtonElement => note().querySelector("button")!
const SEEN_URL = "/en/personal-message/new_player/direction/memo/seen?window=1"

let wide = true
let sent: ReturnType<typeof vi.fn>
let refresh: ReturnType<typeof vi.fn>

async function mountNote(attributes = ""): Promise<void> {
  const html = noteHtml.replace("<section ", `<section ${attributes} `)
  await mount(html, { "service-note": ServiceNoteController })
}

beforeEach(() => {
  useFakeTimers()
  vi.setSystemTime(Date.UTC(2026, 11, 16, 11, 59, 50))
  wide = true
  vi.spyOn(Math, "random").mockReturnValue(0)
  vi.spyOn(window, "matchMedia").mockImplementation(() => ({ matches: wide }) as MediaQueryList)
  sent = vi.fn().mockResolvedValue(new Response(null, { status: 204 }))
  vi.stubGlobal("fetch", sent)
  refresh = vi.fn()
  Object.assign(fakeTurbo().session, { refresh })
})

afterEach(() => {
  stopMounted()
  vi.useRealTimers()
  vi.unstubAllGlobals()
  vi.restoreAllMocks()
})

describe("the service note, on the server markup", () => {
  it("folds and unfolds, telling the server each time", async () => {
    await mountNote()

    toggle().click()
    expect(note().dataset.open).toBe("false")
    expect(toggle().getAttribute("aria-expanded")).toBe("false")

    toggle().click()
    expect(note().dataset.open).toBe("true")
    expect(toggle().getAttribute("aria-expanded")).toBe("true")

    expect(sent.mock.calls.map(([, init]) => JSON.parse(init.body).folded)).toEqual([true, false])
  })

  it.each([
    ["on a wide screen", true, 1],
    ["where the hub hides it", false, 0],
  ])("records a personal message %s: %s", async (_case, isWide, calls) => {
    wide = isWide
    await mountNote(`data-service-note-seen-url-value="${SEEN_URL}"`)

    expect(sent).toHaveBeenCalledTimes(calls)
  })

  it("asks for the next window's note when it starts", async () => {
    await mountNote()

    await vi.advanceTimersByTimeAsync(10_000)

    expect(refresh).toHaveBeenCalledTimes(1)
  })
})
