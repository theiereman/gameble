module Game
  class StartGuidedDuel < Operation
    include PracticeSteps

    def call(player:)
      player = step require_player(player)
      step(season_duels? ? Success() : Failure(:superseded))

      transaction do
        TradeLocks.players(player.id)
        step end_open_practice(player)
        step begin_practice(player, guided: true, challenger_cards: GuidedDuel.cards, opponent_cards: GuidedDuel.bot_cards,
          challenger_draw_order: GuidedDuel.draw_order, opponent_draw_order: GuidedDuel.draw_order)
      end
    end
  end
end
