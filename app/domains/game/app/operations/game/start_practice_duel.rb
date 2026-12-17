module Game
  class StartPracticeDuel < Operation
    include DuelTurnSteps

    def call(player:, deck_token: nil)
      player = step require_player(player)

      transaction do
        TradeLocks.players(player.id)
        step end_open_practice(player)
        step begin_practice(player, deck_token)
      end
    end

    private

    def end_open_practice(player)
      open = DuelSeat.exists?(player_id: player.id, mode: "practice", status: "seated")
      open ? EndPracticeDuel.new.call(player:) : Success()
    end

    def begin_practice(player, deck_token)
      deck = step frozen_deck(player, deck_token)
      bot = PracticeBot.player_for(player)
      duel = Duel.create!(practice_duel(deck))
      DuelSeat.create!(duel:, role: "challenger", player_id: player.id, deck_token: deck.deck_token, recipe: deck.recipe, status: "seated", mode: "practice")
      DuelSeat.create!(duel:, role: "opponent", player_id: bot.id, status: "seated", mode: "practice")
      step publish(PracticeDuelStarted.new(data: { duel_id: duel.id, challenger_id: player.id, opponent_id: bot.id }),
        stream_name: Operation.stream_name(player.id))
      enqueue_bot(duel)
      Success(duel)
    end

    def practice_duel(mine)
      challenger_cards = snapshot(mine)
      opponent_cards = season_duels? ? BotArenaDeck.build : snapshot(BotDeck.build)
      { state: "active", rules_version: DuelRules.current, mode: "practice", started_at: Time.current, move_deadline_at: Time.current + DuelClock::BOT_TURN,
        challenger_cards:, opponent_cards:, **drawn_orders(challenger_cards, opponent_cards) }
    end
  end
end
