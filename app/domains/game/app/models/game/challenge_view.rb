module Game
  class ChallengeView < Data.define(:token, :stream_key, :state, :move_number, :role, :theirs)
    Face = Data.define(:index, :attack, :defence, :card)

    def self.for(duel, seat, locale: nil)
      raise ArgumentError, "the seat is not at this duel" unless seat.duel_id == duel.id

      foe = DuelRules.other(seat.role)
      rows = %w[challenged accepted].include?(duel.state) ? (duel[:"#{foe}_cards"] || []).map { it.symbolize_keys } : []
      cards = locale ? Catalog::CardViews.call(rows.map { it[:card_season_id] }, locale:) : {}
      cards = cards.transform_values { it.with(card_id: nil) } if duel.lanes?
      new(token: duel.token, stream_key: seat.stream_key, state: duel.state.to_sym, move_number: duel.move_number, role: seat.role.to_sym,
        theirs: sorted(rows.map { face(it, cards) }, duel))
    end

    def self.face(row, cards)
      Face.new(index: nil, attack: row[:attack], defence: row[:defence], card: cards[row[:card_season_id]])
    end

    def self.sorted(faces, duel)
      rules = DuelRules.for(duel.rules_version)
      faces.sort_by do |face|
        weight = duel.lanes? ? rules.cost(face.attack, face.defence) : face.attack + face.defence
        [ weight, face.card&.title.to_s, "#{face.card&.id}" ]
      end
    end

    private_class_method :face, :sorted
  end
end
