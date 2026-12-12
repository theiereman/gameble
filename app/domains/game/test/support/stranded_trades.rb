require_relative "shooting_duels"

module StrandedTrades
  include ShootingDuels

  # What the shooting rules left behind when a trade's duel lapsed before a shot: stakes released, the trade still duelled.
  def strand_trade
    duel = challenge_from_trade.value!
    duel = as_shooting(Game::AcceptChallenge.new.call(player: @hugo, token: duel.token, move_number: duel.move_number).value!)
    Game::ReleaseStakes.new.call(player: @lea, duel:).value!
    duel.update_columns(state: "lapsed", ended_at: Time.current, started_at: nil, first_caller: nil)
    Game::DuelSeat.where(duel_id: duel.id).update_all(status: "left")
    Game::DuelNotice.where(duel_id: duel.id).delete_all
    assert_equal [ "duelled", nil ], [ @trade.reload.status, @trade.closed_at ]
  end
end
