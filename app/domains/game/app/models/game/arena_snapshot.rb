module Game
  # The cards a season duel freezes for a side, as stored on the duel and read back into the rules.
  module ArenaSnapshot
    FIELDS = %w[appid card_id family rarity cost attack defence power].freeze

    def self.of(pool_cards)
      pool_cards.map do |card|
        { "appid" => card.appid, "card_id" => card.card_id, "family" => card.family.to_s, "rarity" => card.rarity.to_s, "cost" => card.cost,
          "attack" => card.attack, "defence" => card.defence, "power" => card.power&.to_s }
      end
    end

    def self.card(entry)
      entry = entry.transform_keys(&:to_s)
      DuelRules.arena::Card.new(family: entry.fetch("family").to_sym, rarity: entry.fetch("rarity").to_sym, cost: entry.fetch("cost"),
        attack: entry.fetch("attack"), defence: entry.fetch("defence"), power: entry["power"]&.to_sym)
    end
  end
end
