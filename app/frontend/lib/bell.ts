import { postJson } from "./request"

export const READ_KEYS_PER_POST = 100

export type BellLine = { key: string; path?: string; lasting: boolean; read: boolean }

export function opensTarget(path: string | undefined, pathname: string): boolean {
  return Boolean(path) && path === pathname
}

export function linesSeenHere(lines: BellLine[], pathname: string): string[] {
  return lines.filter((line) => !line.lasting && opensTarget(line.path, pathname)).map((line) => line.key)
}

export function dismissibleKeys(lines: BellLine[]): string[] {
  return lines.filter((line) => !line.lasting).map((line) => line.key)
}

export function hiddenLines(lines: BellLine[], readHere: Set<string>): Set<string> {
  return new Set(lines.filter((line) => !line.lasting && (line.read || readHere.has(line.key))).map((line) => line.key))
}

export function keysToSend(keys: string[], lines: BellLine[], readHere: Set<string>): string[] {
  const readOnServer = new Set(lines.filter((line) => line.read).map((line) => line.key))
  return [...new Set(keys)].filter((key) => key && !readOnServer.has(key) && !readHere.has(key))
}

export type SendRead = {
  url: string
  keys: string[]
  csrfToken: string | null
  fetch?: typeof globalThis.fetch
}

export async function sendRead({ url, keys, csrfToken, fetch: send = globalThis.fetch }: SendRead): Promise<boolean> {
  if (keys.length === 0) return true

  try {
    const response = await postJson(
      url,
      { keys: keys.slice(-READ_KEYS_PER_POST) },
      { token: csrfToken, keepalive: true, fetch: send },
    )
    return response.ok
  } catch {
    return false
  }
}
