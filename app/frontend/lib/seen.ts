import { postJson, type RequestOptions } from "./request"

export async function sendSeen(url: string, options: RequestOptions = {}): Promise<boolean> {
  try {
    return (await postJson(url, undefined, { keepalive: true, ...options })).ok
  } catch {
    return false
  }
}
