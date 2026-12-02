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
      duel = Duel.create!(frozen_duel(first, deck, BotDeck.build))
      DuelSeat.create!(duel:, role: "challenger", player_id: player.id, deck_token: deck.deck_token, status: "seated", mode: "practice")
      DuelSeat.create!(duel:, role: "opponent", player_id: bot.id, status: "seated", mode: "practice")
      step publish(PracticeDuelStarted.new(data: { duel_id: duel.id, challenger_id: player.id, opponent_id: bot.id }),
        stream_name: Operation.stream_name(player.id))
      enqueue_bot(duel) if first == BOT_ROLE
      Success(duel)
    end

    def frozen_duel(first, mine, theirs)
      lives = { first => engine::FIRST_LIFE, engine.other(first) => engine::SECOND_LIFE }
      { state: "active", rules_version: engine::VERSION, mode: "practice", started_at: Time.current, first_caller: first.to_s,
        shooter: first.to_s, challenger_life: lives[:challenger], opponent_life: lives[:opponent],
        move_deadline_at: (Time.current + BOT_DELAY if first == BOT_ROLE),
        challenger_cards: snapshot(mine), opponent_cards: snapshot(theirs) }
    end

    def snapshot(deck)
      deck.card_season_ids.zip(deck.cards).map { |id, card| { card_season_id: id, attack: card.attack, defence: card.defence } }
    end
  end
end
