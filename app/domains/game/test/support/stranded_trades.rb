module StrandedTrades
  def strand_trade
    duel = challenge_from_trade.value!
    Game::AcceptChallenge.new.call(player: @hugo, token: duel.token, move_number: duel.move_number).value!
    travel Game::DuelClock::DEFERRED_START + Game::DuelClock::JOB_DELAY
    Game::SweepDuelDeadlinesJob.perform_now
    assert_equal [ "lapsed", "duelled", nil ], [ duel.reload.state, @trade.reload.status, @trade.closed_at ]
  end
end
