// The app's own confirmation dialog in place of the browser's: resolves true when the player confirms.
export function askConfirmation(message: string): Promise<boolean> {
  const dialog = document.getElementById("confirm-dialog")
  if (!(dialog instanceof HTMLDialogElement)) return Promise.resolve(window.confirm(message))

  dialog.querySelector("[data-confirm-message]")!.textContent = message
  dialog.returnValue = ""
  dialog.showModal()
  return new Promise((resolve) => {
    dialog.addEventListener("close", () => resolve(dialog.returnValue === "confirm"), { once: true })
  })
}
