module Game
  module LiveDuelToken
    def self.call(duel_id)
      Duel.where(id: duel_id, mode: "live").pick(:token)
    end
  end
end
