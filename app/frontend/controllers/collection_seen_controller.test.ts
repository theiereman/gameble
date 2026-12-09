import { describe, expect, it } from "vitest"
import collectionSeen from "../../../test/frontend_fixtures/collection_seen.html?raw"
import { fakeFetch } from "../test/fake_fetch"
import { mount } from "../test/mount"
import CollectionSeenController from "./collection_seen_controller"

const mountSeen = (html: string) => mount(html, { "collection-seen": CollectionSeenController })

describe("the collection watermark", () => {
  it("posts the latest gain the grid shows once rendered, with the CSRF token", async () => {
    const { calls } = fakeFetch({ "POST /fr/library/seen": { status: 204 } })

    await mountSeen(collectionSeen)

    expect(calls).toHaveLength(1)
    expect(calls[0].headers.get("X-CSRF-Token")).toBe("test-csrf-token")
    expect(await calls[0].json()).toEqual({ up_to: "TIME" })
  })

  it("posts nothing while Turbo shows a preview of the page", async () => {
    const { calls } = fakeFetch({ "POST /fr/library/seen": { status: 204 } })
    document.documentElement.setAttribute("data-turbo-preview", "")

    await mountSeen(collectionSeen)
    document.documentElement.removeAttribute("data-turbo-preview")

    expect(calls).toHaveLength(0)
  })

  it("stays quiet when the post fails", async () => {
    fakeFetch({ "POST /fr/library/seen": { status: 500 } })

    await expect(mountSeen(collectionSeen)).resolves.toBeDefined()
  })
})
