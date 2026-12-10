export const secondsLeft = (deadline: number, now: number): number => Math.max(0, Math.ceil((deadline - now) / 1000))

export const secondsText = (format: string, seconds: number): string => format.replace("%{seconds}", String(seconds))
