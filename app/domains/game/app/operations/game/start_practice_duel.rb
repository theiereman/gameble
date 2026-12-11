module Game
  class StartPracticeDuel < Operation
    include DuelTurnSteps

    def call(player:)
      player = step require_player(player)

      transaction do
        TradeLocks.players(player.id)
        step(open_practice(player) || begin_practice(player))
      end
    end

    private

    def open_practice(player)
      seat = DuelSeat.find_by(player_id: player.id, mode: "practice", status: "seated")
      Success(seat.duel) if seat
    end

    def begin_practice(player)
      deck = step FrozenDeck.for(player)
      bot = PracticeBot.player_for(player)
      duel = Duel.create!(lanes_duel(deck, BotDeck.build))
      DuelSeat.create!(duel:, role: "challenger", player_id: player.id, deck_token: deck.deck_token, recipe: deck.recipe, status: "seated", mode: "practice")
      DuelSeat.create!(duel:, role: "opponent", player_id: bot.id, status: "seated", mode: "practice")
      step publish(PracticeDuelStarted.new(data: { duel_id: duel.id, challenger_id: player.id, opponent_id: bot.id }),
        stream_name: Operation.stream_name(player.id))
      enqueue_bot(duel)
      Success(duel)
    end

    def lanes_duel(mine, theirs)
      challenger_cards = snapshot(mine)
      opponent_cards = snapshot(theirs)
      { state: "active", rules_version: DuelRules.current, mode: "practice", started_at: Time.current, move_deadline_at: Time.current + DuelClock::BOT_TURN,
        challenger_cards:, opponent_cards:, **drawn_orders(challenger_cards, opponent_cards) }
    end
  end
end
