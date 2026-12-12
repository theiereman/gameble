export type KeyValueStorage = Pick<Storage, "getItem" | "setItem" | "removeItem">

export function localStore(): Storage | null {
  try {
    return globalThis.localStorage ?? null
  } catch {
    return null
  }
}

export function sessionStore(): Storage | null {
  try {
    return globalThis.sessionStorage ?? null
  } catch {
    return null
  }
}

export function getItem(key: string, storage: KeyValueStorage | null = localStore()): string | null {
  try {
    return storage?.getItem(key) ?? null
  } catch {
    return null
  }
}

export function setItem(key: string, value: string, storage: KeyValueStorage | null = localStore()): boolean {
  try {
    if (!storage) return false
    storage.setItem(key, value)
    return true
  } catch {
    return false
  }
}

export function removeItem(key: string, storage: KeyValueStorage | null = localStore()): void {
  try {
    storage?.removeItem(key)
  } catch {
    return
  }
}
