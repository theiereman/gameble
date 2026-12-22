# Writes version-2 duels as the database holds them: nothing plays one any more, and a finished one stays readable.
module ShootingDuels
  def shooting_rules = Game::DuelRules.of_kind(:shooting)

  # The version-2 duel that stands where this duel of the current rules does; the challenger shoots first.
  def as_shooting(duel)
    attributes = { rules_version: shooting_rules::VERSION, turn_days: nil }
    attributes[:first_caller] = "challenger" if duel.state == "active"
    duel.update_columns(attributes)
    Game::Duel.find(duel.id)
  end

  def finish_shooting(duel, result: "challenger", ending: "ko")
    duel.update_columns(state: "finished", result:, ending:, ended_at: Time.current, move_deadline_at: nil, move_number: duel.move_number + 1)
    Game::DuelSeat.where(duel_id: duel.id).update_all(status: "left")
    Game::Duel.find(duel.id)
  end

  def seat_of(duel, role) = Game::DuelSeat.find_by!(duel_id: duel.id, role: role.to_s)
end
