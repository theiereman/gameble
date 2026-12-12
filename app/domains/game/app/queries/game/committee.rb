module Game
  module Committee
    Member = Data.define(:service, :player, :held)

    def self.call(season_number, viewer:)
      holders = ServiceSeat.where(season_number:).pluck(:service, :player_id).to_h
      return [] if holders.empty?

      players = Accounts::PlayerDirectory.call.where(id: holders.values.compact).index_by(&:id)
      Services::KEYS.map do |service|
        player = players[holders[service]]
        Member.new(service:, player: (player if ProfileAccess.visible?(viewer, player)), held: !holders[service].nil?)
      end
    end
  end
end
