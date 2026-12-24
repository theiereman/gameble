// Imported before Turbo so their popstate listeners run before Turbo's own.
import "../lib/bridge_cache_guard"
import "../lib/back_hold"
import "@hotwired/turbo-rails"
import { Application } from "@hotwired/stimulus"
import { registerControllers } from "stimulus-vite-helpers"

import { askConfirmation } from "../lib/confirm_dialog"
import { refreshScreenWhenItComesBack } from "../lib/foreground_refresh"
import { holdFrameHeightWhileRendering } from "../lib/frame_height_hold"
import { registerControllersWhenUsed } from "../lib/lazy_controllers"
import { keepLocaleOnReturn } from "../lib/locale_return"
import { keepMenuThemeOnEveryPage } from "../lib/menu_theme"
import { keepBoosterOfflineForPlayer } from "../lib/offline_booster"
import { registerStreamActions } from "../lib/stream_actions"
import { connectControllersInLinearTime } from "../lib/stimulus_outlets"
import { rememberTimeZone } from "../lib/time_zone_cookie"

registerStreamActions(window.Turbo)
window.Turbo.config.forms.confirm = askConfirmation
rememberTimeZone()
refreshScreenWhenItComesBack(window.Turbo)
keepLocaleOnReturn()
keepMenuThemeOnEveryPage()
holdFrameHeightWhileRendering()
// iOS shows :active on a tap only when the page listens for touches.
document.addEventListener("touchstart", () => undefined, { passive: true })

connectControllersInLinearTime()
const application = Application.start()
const heavyScreens = ["booster", "deck-editor", "duel", "trade-board"]
registerControllers(
  application,
  import.meta.glob(
    [
      "../controllers/**/*_controller.ts",
      "!../controllers/booster{,_*}_controller.ts",
      "!../controllers/deck_editor{,_*}_controller.ts",
      "!../controllers/duel{,_*}_controller.ts",
      "!../controllers/trade_board{,_*}_controller.ts",
    ],
    { eager: true },
  ),
)
const heavyScreensLoading = registerControllersWhenUsed(
  application,
  import.meta.glob([
    "../controllers/booster{,_*}_controller.ts",
    "../controllers/deck_editor{,_*}_controller.ts",
    "../controllers/duel{,_*}_controller.ts",
    "../controllers/trade_board{,_*}_controller.ts",
  ]),
  heavyScreens,
)
keepBoosterOfflineForPlayer(heavyScreensLoading.allLoaded)
