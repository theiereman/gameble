module Game
  class StartPracticeDuel < Operation
    include DuelShooting

    def call(player:, first: engine::ROLES.sample)
      player = step require_player(player)

      transaction do
        TradeLocks.players(player.id)
        step(open_practice(player) || begin_practice(player, first))
      end
    end

    private

    def open_practice(player)
      seat = DuelSeat.find_by(player_id: player.id, mode: "practice", status: "seated")
      Success(seat.duel) if seat
    end

    def begin_practice(player, first)
      deck = step FrozenDeck.for(player)
      bot = PracticeBot.player_for(player)
      lanes = DuelRules.in_force::KIND == :lanes
      duel = Duel.create!(lanes ? lanes_duel(deck, BotDeck.build) : frozen_duel(first, deck, BotDeck.build))
      DuelSeat.create!(duel:, role: "challenger", player_id: player.id, deck_token: deck.deck_token, recipe: deck.recipe, status: "seated", mode: "practice")
      DuelSeat.create!(duel:, role: "opponent", player_id: bot.id, status: "seated", mode: "practice")
      step publish(PracticeDuelStarted.new(data: { duel_id: duel.id, challenger_id: player.id, opponent_id: bot.id }),
        stream_name: Operation.stream_name(player.id))
      enqueue_bot(duel) if lanes || first == BOT_ROLE
      Success(duel)
    end

    def frozen_duel(first, mine, theirs)
      lives = lives_for(first)
      { state: "active", rules_version: DuelRules.current, mode: "practice", started_at: Time.current, first_caller: first.to_s,
        shooter: first.to_s, challenger_life: lives[:challenger], opponent_life: lives[:opponent],
        move_deadline_at: (Time.current + BOT_DELAY if first == BOT_ROLE),
        challenger_cards: snapshot(mine), opponent_cards: snapshot(theirs) }
    end

    def lanes_duel(mine, theirs)
      challenger_cards = snapshot(mine)
      opponent_cards = snapshot(theirs)
      { state: "active", rules_version: DuelRules.current, mode: "practice", started_at: Time.current, move_deadline_at: Time.current + DuelClock::BOT_TURN,
        challenger_cards:, opponent_cards:, **drawn_orders(challenger_cards, opponent_cards) }
    end
  end
end
