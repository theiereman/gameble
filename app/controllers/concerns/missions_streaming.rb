module MissionsStreaming
  private
    def load_missions_stream(collected:, message:, tone:)
      @bank = Game::BankSummary.call(current_player)
      @missions = Game::Missions::Panel.call(current_player, bank: @bank)
      @primary = showcase_filled?
      @collected = collected
      @message = message
      @tone = tone
    end

    def showcase_filled?
      season = Catalog::PublishedSeason.call
      season.present? && Game::LatestBestCard.call(current_player, season:).present?
    end
end
