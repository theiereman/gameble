module Game
  module Committee
    Member = Data.define(:service, :player)

    def self.call(season_number)
      holders = ServiceSeat.where(season_number:).pluck(:service, :player_id).to_h
      return [] if holders.empty?

      players = Accounts::Player.in_good_standing.where(id: holders.values.compact).index_by(&:id)
      Services::KEYS.map { Member.new(service: it, player: players[holders[it]]) }
    end
  end
end
