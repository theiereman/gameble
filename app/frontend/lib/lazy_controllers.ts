import type { Application, Definition } from "@hotwired/stimulus"
import { definitionsFromGlob, identifierForGlobKey } from "stimulus-vite-helpers"

export type ControllerLoaders = Record<string, () => Promise<unknown>>

type Group = { prefix: string; loaders: ControllerLoaders }

function belongsTo(identifier: string, prefix: string): boolean {
  return identifier === prefix || identifier.startsWith(`${prefix}-`)
}

function declaresOutlets({ controllerConstructor }: Definition): boolean {
  return Object.hasOwn(controllerConstructor, "outlets")
}

// A root renders from its outlets as it connects, so the controllers it reaches are registered before it.
function rootsLast(definitions: Definition[]): Definition[] {
  return [...definitions.filter((definition) => !declaresOutlets(definition)), ...definitions.filter(declaresOutlets)]
}

function groupsOf(loaders: ControllerLoaders, prefixes: string[]): Group[] {
  return prefixes.map((prefix) => ({
    prefix,
    loaders: Object.fromEntries(
      Object.entries(loaders).filter(([path]) => belongsTo(identifierForGlobKey(path) ?? "", prefix)),
    ),
  }))
}

function identifiersIn(element: Element): string[] {
  return (element.getAttribute("data-controller") ?? "").split(/\s+/).filter(Boolean)
}

function elementsNamingControllers(root: Node): Element[] {
  if (!(root instanceof Element)) return []
  return [...(root.matches("[data-controller]") ? [root] : []), ...root.querySelectorAll("[data-controller]")]
}

export function registerControllersWhenUsed(
  application: Application,
  loaders: ControllerLoaders,
  prefixes: string[],
): { allLoaded: () => Promise<void> } {
  const pending = new Map<string, Promise<void>>()
  const groups = groupsOf(loaders, prefixes)

  async function register(group: Group): Promise<void> {
    const entries = await Promise.all(
      Object.entries(group.loaders).map(async ([path, load]) => [path, await load()] as const),
    )
    const modules = Object.fromEntries(entries) as Record<string, { default: never }>
    application.load(rootsLast(definitionsFromGlob(modules)))
  }

  function ensure(group: Group): void {
    if (pending.has(group.prefix)) return
    pending.set(
      group.prefix,
      register(group).catch((error: unknown) => {
        pending.delete(group.prefix)
        console.error(`Could not load the ${group.prefix} controllers`, error)
      }),
    )
  }

  function scan(elements: Element[]): void {
    for (const element of elements)
      for (const identifier of identifiersIn(element)) {
        const group = groups.find(({ prefix }) => belongsTo(identifier, prefix))
        if (group) ensure(group)
      }
  }

  const observer = new MutationObserver((records) => {
    for (const record of records) {
      if (record.type === "attributes") scan(elementsNamingControllers(record.target))
      else record.addedNodes.forEach((node) => scan(elementsNamingControllers(node)))
    }
  })
  observer.observe(document, { childList: true, subtree: true, attributes: true, attributeFilter: ["data-controller"] })
  scan(elementsNamingControllers(document.documentElement))
  return { allLoaded: async () => void (await Promise.all(pending.values())) }
}
