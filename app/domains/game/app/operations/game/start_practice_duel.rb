module Game
  class StartPracticeDuel < Operation
    include PracticeSteps

    def call(player:, deck_token: nil)
      player = step require_player(player)

      transaction do
        TradeLocks.players(player.id)
        step end_open_practice(player)
        deck = step frozen_deck(player, deck_token)
        challenger_cards = snapshot(deck)
        opponent_cards = season_duels? ? BotArenaDeck.against(deck.deck_token) : snapshot(BotDeck.build)
        step begin_practice(player, seat: { deck_token: deck.deck_token, recipe: deck.recipe }, challenger_cards:, opponent_cards:,
          **drawn_orders(challenger_cards, opponent_cards))
      end
    end
  end
end
