// Imported before Turbo so their popstate listeners run before Turbo's own.
import "../lib/bridge_cache_guard"
import "../lib/back_hold"
import "@hotwired/turbo-rails"
import { Application } from "@hotwired/stimulus"
import { registerControllers } from "stimulus-vite-helpers"

import { askConfirmation } from "../lib/confirm_dialog"
import { keepLocaleOnReturn } from "../lib/locale_return"
import { keepMenuThemeOnEveryPage } from "../lib/menu_theme"
import { keepBoosterOfflineForPlayer } from "../lib/offline_booster"
import { registerStreamActions } from "../lib/stream_actions"
import { connectControllersInLinearTime } from "../lib/stimulus_outlets"
import { rememberTimeZone } from "../lib/time_zone_cookie"

registerStreamActions(window.Turbo)
window.Turbo.config.forms.confirm = askConfirmation
rememberTimeZone()
keepLocaleOnReturn()
keepMenuThemeOnEveryPage()
keepBoosterOfflineForPlayer()

connectControllersInLinearTime()
const application = Application.start()
registerControllers(application, import.meta.glob("../controllers/**/*_controller.ts", { eager: true }))
