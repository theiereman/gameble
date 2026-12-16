module Game
  # Whether two players may duel: connected, or on opposing rosters of a war whose window holds the time.
  module DuelEligibility
    def self.allowed?(first, second, at: Time.current) = Connections.connected?(first, second) || Squads::WarBetween.for(first, second, at:).present?

    # A stake rides only between connected players, whatever war the duel carries.
    def self.stake_allowed?(first, second) = Connections.connected?(first, second)
  end
end
