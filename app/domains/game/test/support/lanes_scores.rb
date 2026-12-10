# Rewrites a duel as a lanes duel the challenger won on points at the given scores.
module LanesScores
  def win_on_points(duel, challenger_score:, opponent_score:)
    Game::Duel.where(id: duel.id).update_all(state: "finished", result: "challenger", ending: "points", ended_at: Time.current,
      rules_version: Game::DuelRules.of_kind(:lanes)::VERSION, challenger_score:, opponent_score:)
    Game::DuelSeat.where(duel_id: duel.id).update_all(status: "left")
  end
end
