module Game
  # What the data export holds of a player's season duels: their decks, their ratings and the duels under way as their seat sees them.
  module SeasonExportOf
    DeckRow = Data.define(:name, :card_ids)
    RatingRow = Data.define(:season, :rating, :wins, :losses, :draws)
    SideRow = Data.define(:score, :hand, :cards_in_hand)
    Ongoing = Data.define(:turn, :yours, :theirs, :placed, :turns, :stakes) do
      def card_ids = yours.hand + placed.map(&:card_id) + turns.flat_map(&:card_ids)
    end
    Result = Data.define(:decks, :ratings, :ongoing_duels) do
      def card_ids = decks.flat_map(&:card_ids) + ongoing_duels.flat_map(&:card_ids)
    end

    def self.call(player) = Result.new(decks: decks(player), ratings: ratings(player), ongoing_duels: ongoing_duels(player))

    def self.decks(player) = ArenaDeck.where(player_id: player.id).order(:id).pluck(:name, :card_ids).map { DeckRow.new(*it) }

    def self.ratings(player)
      ArenaRating.where(player_id: player.id).order(:season).pluck(:season, :rating, :wins, :losses, :draws).map { RatingRow.new(*it) }
    end

    def self.ongoing_duels(player)
      DuelSeat.where(player_id: player.id).joins(:duel).where(game_duels: { state: "active", rules_version: DuelRules.arena::VERSION })
        .where.not(game_duels: { mode: "practice" }).includes(duel: [ :seats, :placements, :stakes ]).order("game_duels.started_at", :id)
        .map { ongoing(it) }
    end

    def self.ongoing(seat)
      view = ArenaSeatView.for(seat.duel, seat, locale: I18n.locale)
      side = ->(of, hand) { SideRow.new(score: of.score, hand:, cards_in_hand: of.hand_count) }
      Ongoing.new(turn: view.turn, yours: side.call(view.mine, view.mine.hand.map(&:card_id)), theirs: side.call(view.theirs, []),
        placed: view.committed.map { ExportOf::DuelPlacementRow.new(card_id: it.face.card_id, lane: it.slot + 1) },
        turns: ExportOf.duel_turns(seat.duel, seat.role), stakes: ExportOf.stakes(seat.duel, seat.role))
    end
    private_class_method :decks, :ratings, :ongoing_duels, :ongoing
  end
end
