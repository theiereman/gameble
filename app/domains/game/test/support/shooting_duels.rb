# Writes version-2 duels as the database holds them: nothing starts one any more, and a finished one stays readable.
module ShootingDuels
  LIVES = [ 22, 21 ].freeze

  def shooting_rules = Game::DuelRules.of_kind(:shooting)

  # The version-2 duel that stands where this duel of the current rules does; the challenger shoots first.
  def as_shooting(duel)
    attributes = { rules_version: shooting_rules::VERSION, turn_days: nil, shot_days: duel.turn_days }
    if duel.state == "active"
      attributes.merge!(first_caller: "challenger", shooter: "challenger", challenger_life: LIVES.first, opponent_life: LIVES.last)
    end
    duel.update_columns(attributes)
    Game::Duel.find(duel.id)
  end

  # Plays the shooter's first card at the first card in front, until the duel is over; the finished duel.
  def play_out(duel)
    duel = record_shot(duel) until duel.state == "finished"
    duel
  end

  # Writes the shooter's next shot as the version-2 rules resolve it, and where it leaves the duel.
  def record_shot(duel, roll: 0)
    duel = Game::Duel.find(duel.id)
    state = duel.engine_state
    shooter = state.shooter
    foe = shooting_rules.other(shooter)
    card = state.hand(shooter).first
    target = state.front_row(foe).first
    after = shooting_rules.apply(state, shooting_rules::Shot.new(shooter:, card:, target:, roll: (roll if target), seum: false))
    lives = after.lives.transform_values { [ it, 0 ].max }
    write_shot(duel, state, after, shooter:, card:, target:, roll: (roll if target), lives:)
    conclude_shot(duel, after, lives)
  end

  def seat_of(duel, role) = Game::DuelSeat.find_by!(duel_id: duel.id, role: role.to_s)

  private

  def write_shot(duel, state, after, shooter:, card:, target:, roll:, lives:)
    Game::DuelShot.create!(duel:, number: duel.shots.size + 1, shooter: shooter.to_s, card_index: card, target_index: target,
      attack: state.card(shooter, card).attack, defence: target && state.card(shooting_rules.other(shooter), target).defence, roll:,
      hit: after.last.hit, damage: after.last.damage, riposte: after.last.riposte, challenger_life_after: lives[:challenger],
      opponent_life_after: lives[:opponent])
  end

  def conclude_shot(duel, after, lives)
    ended = { state: "finished", result: after.winner.to_s, ending: after.ending.to_s, ended_at: Time.current, move_deadline_at: nil }
    duel.update_columns(move_number: duel.move_number + 1, shooter: after.shooter.to_s, challenger_life: lives[:challenger],
      opponent_life: lives[:opponent], **(after.over? ? ended : {}))
    Game::DuelSeat.where(duel_id: duel.id).update_all(status: "left") if after.over?
    Game::Duel.find(duel.id)
  end
end
