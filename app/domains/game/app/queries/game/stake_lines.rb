module Game
  module StakeLines
    Line = Data.define(:card_season_id, :quantity)

    def self.call(duel)
      lines = DuelStake.where(duel_id: duel.id).order(:card_season_id).group_by(&:side)
      DuelStake::SIDES.index_with { |side| lines.fetch(side, []).map { Line.new(it.card_season_id, it.quantity) } }
    end
  end
end
