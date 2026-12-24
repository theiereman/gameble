import type { BoosterState } from "./booster"
import { rememberPack } from "./booster_page"
import { csrfToken } from "./request"
import { dispatchGameble } from "./events"
import { repostHref, sendRepost } from "./repost"

export type CardExitHost = Readonly<{
  state: () => BoosterState | undefined
  repostUrl: string
  reposted: string
  repostFailed: string
}>

export class CardExit {
  constructor(private readonly host: CardExitHost) {}

  rememberHand(): void {
    const answer = this.host.state()?.answer
    if (answer) rememberPack(answer.pack.token)
  }

  async repost(index: number): Promise<void> {
    const { host } = this
    const card = host.state()?.answer?.cards[index]
    if (!card || !host.repostUrl) return
    const result = await sendRepost({ url: repostHref(host.repostUrl, card.slug, card.season), csrfToken: csrfToken() })
    const message =
      result.kind === "reposted" ? host.reposted : result.kind === "refused" ? result.message : host.repostFailed
    dispatchGameble("gameble:toast", { message, tone: result.kind === "reposted" ? "notice" : "alert" })
  }
}
