// A headless Chromium driven over its DevTools protocol, with no dependency beyond Node.
import { spawn } from "node:child_process"
import { mkdtempSync, rmSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"

export const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms))

export async function launch({ width, height, scale }) {
  const profile = mkdtempSync(join(tmpdir(), "duel-tutorial-profile-"))
  const chromium = spawn(
    process.env.CHROME_BIN || "chromium",
    ["--headless=new", "--remote-debugging-port=0", `--user-data-dir=${profile}`, "--hide-scrollbars", "about:blank"],
    { stdio: ["ignore", "ignore", "pipe"] },
  )
  const endpoint = await new Promise((resolve) => {
    chromium.stderr.on("data", (data) => {
      const found = String(data).match(/DevTools listening on (\S+)/)
      if (found) resolve(found[1])
    })
  })
  const socket = new WebSocket(endpoint)
  await new Promise((resolve) => socket.addEventListener("open", resolve, { once: true }))

  const pending = new Map()
  let nextId = 0
  socket.addEventListener("message", ({ data }) => {
    const message = JSON.parse(data)
    const waiting = pending.get(message.id)
    if (!waiting) return
    pending.delete(message.id)
    if (message.error) waiting.reject(new Error(message.error.message))
    else waiting.resolve(message.result)
  })
  const send = (method, params = {}, sessionId) =>
    new Promise((resolve, reject) => {
      pending.set(++nextId, { resolve, reject })
      socket.send(JSON.stringify({ id: nextId, method, params, sessionId }))
    })

  const { targetId } = await send("Target.createTarget", { url: "about:blank" })
  const { sessionId } = await send("Target.attachToTarget", { targetId, flatten: true })
  const page = (method, params) => send(method, params, sessionId)
  const resize = (tall = height) =>
    page("Emulation.setDeviceMetricsOverride", { width, height: tall, deviceScaleFactor: scale, mobile: true })
  await resize()
  await page("Emulation.setTouchEmulationEnabled", { enabled: true })

  const evaluate = async (expression) => {
    const { result, exceptionDetails } = await page("Runtime.evaluate", {
      expression,
      awaitPromise: true,
      returnByValue: true,
    })
    if (exceptionDetails) throw new Error(`${exceptionDetails.exception?.description} in ${expression}`)
    return result.value
  }

  const waitFor = async (selector) => {
    for (let tries = 0; tries < 200; tries++) {
      if (await evaluate(`!!document.querySelector(${JSON.stringify(selector)})`)) return
      await sleep(100)
    }
    throw new Error(`nothing matches ${selector}`)
  }

  // A real click: the app tells a pointer from a synthetic click, which it treats as a key press.
  const tap = async (x, y) => {
    for (const type of ["mousePressed", "mouseReleased"])
      await page("Input.dispatchMouseEvent", { type, x, y, button: "left", clickCount: 1 })
  }

  const close = async () => {
    await send("Browser.close")
    await new Promise((resolve) => chromium.once("exit", resolve))
    rmSync(profile, { recursive: true, force: true })
  }

  return { page, evaluate, waitFor, tap, resize, close }
}
