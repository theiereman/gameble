// Runs only the last action asked for within the delay, so a pointer sweeping past many things changes nothing
// until it rests. A wait of zero runs at once and still drops what was pending.
export function settler(delay: number): (run: () => void, wait?: number) => void {
  let timer: ReturnType<typeof setTimeout> | undefined
  return (run, wait = delay) => {
    clearTimeout(timer)
    if (wait === 0) return run()
    timer = setTimeout(run, wait)
  }
}
