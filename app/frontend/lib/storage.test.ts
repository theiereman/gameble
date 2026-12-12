import { describe, expect, it } from "vitest"
import { getItem, localStore, removeItem, sessionStore, setItem, type KeyValueStorage } from "./storage"

function memory(): KeyValueStorage {
  const items = new Map<string, string>()
  return {
    getItem: (key) => items.get(key) ?? null,
    setItem: (key, value) => void items.set(key, value),
    removeItem: (key) => void items.delete(key),
  }
}

const refusing: KeyValueStorage = {
  getItem: () => {
    throw new Error("refused")
  },
  setItem: () => {
    throw new Error("refused")
  },
  removeItem: () => {
    throw new Error("refused")
  },
}

describe("storage helpers", () => {
  it("reads, writes and removes", () => {
    const storage = memory()
    expect(getItem("k", storage)).toBeNull()
    expect(setItem("k", "v", storage)).toBe(true)
    expect(getItem("k", storage)).toBe("v")
    removeItem("k", storage)
    expect(getItem("k", storage)).toBeNull()
  })

  it("never throws when the storage refuses", () => {
    expect(getItem("k", refusing)).toBeNull()
    expect(setItem("k", "v", refusing)).toBe(false)
    expect(() => removeItem("k", refusing)).not.toThrow()
  })

  it("does nothing without a storage", () => {
    expect(getItem("k", null)).toBeNull()
    expect(setItem("k", "v", null)).toBe(false)
    expect(() => removeItem("k", null)).not.toThrow()
  })

  it("is null when the browser refuses access to its storage", () => {
    Object.defineProperty(globalThis, "sessionStorage", {
      configurable: true,
      get: () => {
        throw new DOMException("denied", "SecurityError")
      },
    })
    expect(sessionStore()).toBeNull()
    delete (globalThis as { sessionStorage?: unknown }).sessionStorage
    expect(sessionStore()).toBeNull()
    expect(localStore()).toBeNull()
  })
})
