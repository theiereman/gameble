import { draftOf, type Placement } from "./duel_lanes"

type FetchDetail = { fetchResponse: { succeeded: boolean; redirected: boolean } }

type SubmitDetail = {
  formSubmission: { formElement: HTMLFormElement }
  success: boolean
  fetchResponse?: { redirected: boolean }
}

export function fillForm(form: HTMLFormElement, field: HTMLTemplateElement, layout: Placement[]): void {
  form.querySelectorAll("input[name^='cards']").forEach((input) => input.remove())
  for (const { index, lane } of layout) {
    const inputs = field.content.cloneNode(true) as DocumentFragment
    inputs.querySelector<HTMLInputElement>("[name='cards[][card]']")!.value = String(index)
    inputs.querySelector<HTMLInputElement>("[name='cards[][lane]']")!.value = String(lane)
    form.append(inputs)
  }
}

// A refused or unsent placement keeps the layout, for the board then on the page to say so; `repaint` reaches it.
export function awaitAnswer(form: HTMLFormElement, token: string, repaint: () => void): void {
  // Turbo would draw an error page over the board: an error that is not a redirect is only reported.
  const received = (event: Event): void => {
    const { fetchResponse } = (event as CustomEvent<FetchDetail>).detail
    const ours = event.target === (form.isConnected ? form : document.documentElement)
    if (ours && !fetchResponse.succeeded && !fetchResponse.redirected) event.preventDefault()
  }
  const answered = (event: Event): void => {
    const { formSubmission, success, fetchResponse } = (event as CustomEvent<SubmitDetail>).detail
    if (formSubmission.formElement !== form) return
    document.removeEventListener("turbo:submit-end", answered)
    document.removeEventListener("turbo:before-fetch-response", received)
    const draft = draftOf(token)
    if (!draft || (success && fetchResponse && !fetchResponse.redirected)) return
    draft.sending = false
    draft.failed = !fetchResponse || (!success && !fetchResponse.redirected)
    repaint()
  }
  document.addEventListener("turbo:before-fetch-response", received)
  document.addEventListener("turbo:submit-end", answered)
}
