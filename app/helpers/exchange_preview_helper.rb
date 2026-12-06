module ExchangePreviewHelper
  def exchange_preview_cache_key
    [ "market-exchange-preview", I18n.locale, ChartVersions::SnapshotDated.current.version, exchange_preview_circulation_shown? ]
  end

  def exchange_preview_circulation
    return unless exchange_preview_circulation_shown?

    reactor = Game::Market::EconomySeries.reactor(through: ChartVersions::SnapshotDated.current.drawn_through)
    reactor.last_circulation unless reactor.empty?
  end

  private
    def exchange_preview_circulation_shown?
      Game::Market::ChartPublications.visible_kinds(current_player).include?("reactor")
    end
end
