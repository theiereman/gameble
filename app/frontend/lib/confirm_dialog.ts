let openings = 0

// The app's own confirmation dialog in place of the browser's: resolves true when the player confirms.
export function askConfirmation(message: string): Promise<boolean> {
  const dialog = document.getElementById("confirm-dialog")
  if (!(dialog instanceof HTMLDialogElement)) return Promise.resolve(window.confirm(message))

  dialog.querySelector("[data-confirm-message]")!.textContent = message
  return confirmedIn(dialog)
}

// Opens a dialog whose form answers "confirm" or anything else, and resolves true on "confirm".
export function confirmedIn(dialog: HTMLDialogElement): Promise<boolean> {
  dialog.returnValue = ""
  dialog.showModal()
  const opening = ++openings
  return new Promise((resolve) => {
    // The browser fires close in a later task, so a dialog asked again at once still receives the previous close.
    const closed = (): void => {
      if (dialog.open && opening === openings) return
      dialog.removeEventListener("close", closed)
      resolve(!dialog.open && dialog.returnValue === "confirm")
    }
    dialog.addEventListener("close", closed)
  })
}
