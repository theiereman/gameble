module Game
  module DuelForBoard
    def self.call(id)
      Duel.includes(:seats, :placements).find_by(id:)
    end
  end
end
