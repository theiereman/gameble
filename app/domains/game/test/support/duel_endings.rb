# Ends an open duel the way and with the winner a test chooses, through the steps a duel's last turn takes.
module DuelEndings
  def end_on_points(duel, winner:) = end_through_steps(duel, ending: :points, winner:)

  def end_through_steps(duel, ending:, winner:)
    operation = Class.new(Game::Operation) do
      include Game::DuelTurnSteps

      def call(player:, duel:, ending:, winner:)
        step require_player(player)
        transaction do
          duel, seats = lock_duel(duel)
          step finish(duel, seats, ending:, winner:, attributes: { move_number: next_move(duel), move_deadline_at: nil })
        end
      end
    end
    operation.new.call(player: Accounts::PlayerById.call(duel.seats.find_by!(role: "challenger").player_id), duel:, ending:, winner:).value!
  end
end
