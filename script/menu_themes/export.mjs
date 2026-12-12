#!/usr/bin/env node
// Exports the menu themes' stylesheet, app/frontend/styles/menu-themes.css,
// from the colour scheme of each theme set (script/menu_themes/schemes.mjs)
// and the original colours of tokens.css. The rules that turn a scheme into
// a theme's colours are in themes.mjs.
//
//   node script/menu_themes/export.mjs           # writes the stylesheet when it changed
//   node script/menu_themes/export.mjs --check   # exits 1 when the stylesheet differs
//   either of them with --out <file>             # another file than app/frontend/styles/menu-themes.css
//
// Either one exits 1 and writes nothing when a theme's text is under the
// contrast floor, naming the theme and the pair of colours.
import { existsSync, readFileSync, writeFileSync } from "node:fs"
import { dirname, join, relative, resolve } from "node:path"
import { fileURLToPath } from "node:url"
import * as prettier from "prettier"
import { THEME_KEYS, THEME_SCHEMES, menuThemesStylesheet } from "./themes.mjs"

const root = join(dirname(fileURLToPath(import.meta.url)), "../..")
const SHEET = join(root, "app/frontend/styles/menu-themes.css")
const TOKENS = join(root, "app/frontend/styles/tokens.css")

const args = process.argv.slice(2)
const outAt = args.indexOf("--out")
if (outAt !== -1 && !args[outAt + 1]) {
  console.error("--out needs a path.\nusage: node script/menu_themes/export.mjs [--check] [--out <file>]")
  process.exit(1)
}
const out = outAt === -1 ? SHEET : resolve(args[outAt + 1])
const shown = relative(root, out).startsWith("..") ? out : relative(root, out)

function stylesheet() {
  try {
    return menuThemesStylesheet(THEME_KEYS, THEME_SCHEMES, readFileSync(TOKENS, "utf8"))
  } catch (error) {
    if (!error.failures) throw error
    console.error(`${error.message}\nNothing written: change the theme's scheme in script/menu_themes/schemes.mjs.`)
    process.exit(1)
  }
}

const css = await prettier.format(stylesheet(), { ...(await prettier.resolveConfig(SHEET)), parser: "css" })
const upToDate = existsSync(out) && readFileSync(out, "utf8") === css

if (args.includes("--check")) {
  if (!upToDate) {
    console.error(`differs: ${shown}\nRun node script/menu_themes/export.mjs and commit the result.`)
    process.exit(1)
  }
  console.log(`${THEME_KEYS.length} menu themes up to date`)
} else {
  if (!upToDate) writeFileSync(out, css)
  console.log(`${THEME_KEYS.length} menu themes in ${shown} (${upToDate ? "unchanged" : "written"})`)
}
