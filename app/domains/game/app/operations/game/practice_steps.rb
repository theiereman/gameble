module Game
  # Seats a player against their bot; only one practice duel is open at a time.
  module PracticeSteps
    include DuelTurnSteps

    private

    def end_open_practice(player)
      open = DuelSeat.exists?(player_id: player.id, mode: "practice", status: "seated")
      open ? EndPracticeDuel.new.call(player:) : Success()
    end

    def begin_practice(player, seat: {}, **cards_and_orders)
      bot = PracticeBot.player_for(player)
      duel = Duel.create!(state: "active", rules_version: DuelRules.current, mode: "practice", started_at: Time.current,
        move_deadline_at: Time.current + DuelClock::BOT_TURN, **cards_and_orders)
      DuelSeat.create!(duel:, role: "challenger", player_id: player.id, status: "seated", mode: "practice", **seat)
      DuelSeat.create!(duel:, role: "opponent", player_id: bot.id, status: "seated", mode: "practice")
      step publish(PracticeDuelStarted.new(data: { duel_id: duel.id, challenger_id: player.id, opponent_id: bot.id }),
        stream_name: Operation.stream_name(player.id))
      enqueue_bot(duel)
      Success(duel)
    end
  end
end
