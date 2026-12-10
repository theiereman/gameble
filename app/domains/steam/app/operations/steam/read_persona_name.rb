module Steam
  class ReadPersonaName < ApplicationOperation
    def call(steam_id:)
      WebApi.new.get_player_summary(steamid: steam_id)
    rescue WebApi::BrokenKey => error
      Rails.error.report(error)
      step Failure(:steam_unavailable)
    rescue WebApi::Error => error
      Rails.logger.warn("Steam persona name not read at sign-in: #{error.message}")
      step Failure(:steam_unavailable)
    rescue StandardError => error
      Rails.error.report(error)
      step Failure(:steam_unavailable)
    end
  end
end
