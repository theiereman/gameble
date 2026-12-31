module Game
  class ChallengeView < Data.define(:token, :stream_key, :state, :move_number, :role, :theirs)
    Face = Data.define(:index, :attack, :defence, :card)
    SeasonCard = Data.define(:id, :title, :image_url, :rarity, :cost)

    def self.for(duel, seat, locale: nil)
      raise ArgumentError, "the seat is not at this duel" unless seat.duel_id == duel.id

      foe = DuelRules.other(seat.role)
      rows = %w[challenged accepted].include?(duel.state) ? (duel[:"#{foe}_cards"] || []).map { it.symbolize_keys } : []
      cards = duel.arena? ? {} : cards_of(rows, duel, locale)
      new(token: duel.token, stream_key: seat.stream_key, state: duel.state.to_sym, move_number: duel.move_number, role: seat.role.to_sym,
        theirs: duel.arena? ? season_faces(rows, locale) : sorted(rows.map { face(it, cards) }, duel))
    end

    def self.season_faces(rows, locale)
      shown = locale ? Catalog::CardFaces.call(rows.pluck(:card_id), locale:) : {}
      faces = rows.map do |row|
        card = shown[row[:card_id]]
        Face.new(index: nil, attack: row[:attack], defence: row[:defence], card: SeasonCard.new(id: card&.slug,
          title: card&.title || DuelRules.arena::Pool.of(row[:appid])&.title, image_url: card&.image_url, rarity: row[:rarity], cost: row[:cost]))
      end
      faces.sort_by { [ it.card.cost, it.card.title.to_s ] }
    end

    def self.cards_of(rows, duel, locale)
      return {} unless locale

      cards = Catalog::CardViews.call(rows.pluck(:card_season_id), locale:)
      duel.lanes? ? cards.transform_values { it.with(card_id: nil) } : cards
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

    private_class_method :face, :sorted, :season_faces, :cards_of
  end
end
