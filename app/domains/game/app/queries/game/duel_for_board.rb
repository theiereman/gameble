module Game
  module DuelForBoard
    def self.call(id)
      Duel.includes(:seats, :shots, :placements).find_by(id:)
    end
  end
end
