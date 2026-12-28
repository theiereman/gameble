module ExchangesHelper
  SCREEN_FRAME = "exchanges-screen".freeze
  ANDROID_APP = "Hotwire Native Android".freeze
  FOLLOWS_ADDRESS = "follows-address".freeze

  def exchanges_tab_link(tab)
    way = app_returns_to_first_address? ? { turbo_action: "replace" } : { turbo_frame: SCREEN_FRAME }
    { turbo_prefetch: false, action: "exchanges-tabs#follow", exchanges_tabs_target: "tab", tab: }.merge(way)
  end

  # Hotwire Native Android before 1.5 comes back to the address a screen was opened at, not to the one it took since.
  def app_returns_to_first_address? = app_user_agent.include?(ANDROID_APP) && app_user_agent.exclude?(FOLLOWS_ADDRESS)

  def kept_exchanges_tab
    @kept_exchanges_tab ||= Game::ExchangesTab.call(current_player)
  end

  def exchanges_badge_suffix(waiting:, outbid:)
    parts = [
      (t("shell.exchanges.trades", count: waiting, number: number_with_delimiter(waiting)) if waiting.positive?),
      (t("shell.exchanges.auctions", count: outbid, number: number_with_delimiter(outbid)) if outbid.positive?)
    ].compact
    case parts
    in [ trades, auctions ] then t("shell.exchanges.to_see_both", trades:, auctions:)
    in [ part ] then t("shell.exchanges.to_see_one", part:)
    in [] then ""
    end
  end

  def count_badge(count, spoken, class:)
    return unless count.positive?

    safe_join([ tag.span(spoken, class: "visually-hidden"), tag.span(number_with_delimiter(count), class:, aria: { hidden: true }) ])
  end
end
