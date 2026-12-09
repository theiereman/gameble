import { Application, type ControllerConstructor } from "@hotwired/stimulus"
import { registerControllers } from "stimulus-vite-helpers"
import { serverTemplate } from "../lib/server_html"

const everyController = import.meta.glob("../controllers/**/*_controller.ts", { eager: true })

let running: Application | null = null

export function stopMounted() {
  // Stopping the application leaves its controllers connected, and what they listen to on window and document.
  running?.unload(running.router.modules.map((module) => module.identifier))
  running?.stop()
  running = null
}

// Puts server markup in the body and starts Stimulus on it, with the named controllers or with all of them as the entrypoint registers them.
export async function mount(
  html: string,
  controllers: Record<string, ControllerConstructor> | "all",
): Promise<Application> {
  stopMounted()
  document.body.replaceChildren(serverTemplate(html).content)
  const application = Application.start()
  if (controllers === "all") registerControllers(application, everyController)
  else for (const [identifier, controller] of Object.entries(controllers)) application.register(identifier, controller)
  running = application
  await Promise.resolve()
  return application
}
