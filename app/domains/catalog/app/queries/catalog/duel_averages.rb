module Catalog
  # The attack and defence of the average published card: the card a deck meets when nothing else is known.
  module DuelAverages
    Averages = Data.define(:attack, :defence)

    def self.call
      attack, defence = CardSeason.joins(:season).where(catalog_seasons: { status: "published" }).where.not(duel_attack: nil)
        .pick(Arel.sql("avg(duel_attack)"), Arel.sql("avg(duel_defence)"))
      Averages.new(attack: (attack || 0).to_f.round(2), defence: (defence || 0).to_f.round(2))
    end
  end
end
