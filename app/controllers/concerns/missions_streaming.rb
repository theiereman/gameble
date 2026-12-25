module MissionsStreaming
  private
    def answer_collection(collected:, message:, tone:)
      respond_to do |format|
        format.turbo_stream { load_missions_stream(collected:, message:, tone:) }
        format.html { redirect_back_or_to home_path, tone => message, status: :see_other }
      end
    end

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
