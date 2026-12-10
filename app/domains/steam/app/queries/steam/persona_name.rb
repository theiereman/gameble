module Steam
  module PersonaName
    def self.call(steam_id)
      WebApi.new.get_player_summary(steamid: steam_id)
    rescue WebApi::BrokenKey => error
      Rails.error.report(error)
      nil
    rescue WebApi::Error => error
      Rails.logger.warn("Steam persona name not read at sign-in: #{error.message}")
      nil
    rescue StandardError => error
      Rails.error.report(error)
      nil
    end
  end
end
