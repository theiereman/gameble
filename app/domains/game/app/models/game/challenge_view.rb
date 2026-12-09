module Game
  class ChallengeView < Data.define(:token, :stream_key, :state, :move_number, :role, :theirs)
    def self.for(duel, seat, locale: nil)
      foe = DuelRules.shooting.other(seat.role.to_sym)
      rows = %w[challenged accepted].include?(duel.state) ? (duel[:"#{foe}_cards"] || []).map { it.symbolize_keys } : []
      cards = locale ? Catalog::CardViews.call(rows.map { it[:card_season_id] }, locale:) : {}
      new(token: duel.token, stream_key: seat.stream_key, state: duel.state.to_sym, move_number: duel.move_number, role: seat.role.to_sym,
        theirs: sorted(rows.map { face(it, cards) }))
    end

    def self.face(row, cards)
      DuelView::Face.new(index: nil, attack: row[:attack], defence: row[:defence], card: cards[row[:card_season_id]])
    end

    def self.sorted(faces) = faces.sort_by { [ it.attack + it.defence, it.card&.title.to_s, "#{it.card&.id}" ] }

    private_class_method :face, :sorted
  end
end
