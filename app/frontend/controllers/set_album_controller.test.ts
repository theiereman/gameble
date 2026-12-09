import { describe, expect, it } from "vitest"
import setAlbum from "../../../test/frontend_fixtures/set_album.html?raw"
import { LAST_ALBUM_KEY } from "../lib/last_album"
import { mount } from "../test/mount"
import SetAlbumController from "./set_album_controller"

const mountAlbum = () => mount(setAlbum, { "set-album": SetAlbumController })

describe("the set album", () => {
  it("puts the focus on its heading and remembers the album it shows", async () => {
    window.history.pushState({}, "", "/en/library/sets/theme/horror")

    await mountAlbum()

    expect(document.activeElement?.id).toBe("set-album-heading")
    expect(window.sessionStorage.getItem(LAST_ALBUM_KEY)).toBe("/en/library/sets/theme/horror")
  })

  it("does nothing while Turbo shows a preview of the page", async () => {
    document.documentElement.setAttribute("data-turbo-preview", "")

    await mountAlbum()
    document.documentElement.removeAttribute("data-turbo-preview")

    expect(document.activeElement?.id).not.toBe("set-album-heading")
    expect(window.sessionStorage.getItem(LAST_ALBUM_KEY)).toBeNull()
  })
})
