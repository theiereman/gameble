# Ends an open practice duel on points with the winner a test chooses, through the steps a duel's last turn takes.
module PracticeEndings
  def end_practice_on_points(duel, winner:)
    ending = Class.new(Game::Operation) do
      include Game::DuelTurnSteps

      def call(player:, duel:, winner:)
        step require_player(player)
        transaction do
          duel, seats = lock_duel(duel)
          step finish(duel, seats, ending: :points, winner:, attributes: { move_number: next_move(duel), move_deadline_at: nil })
        end
      end
    end
    ending.new.call(player: Accounts::PlayerById.call(duel.seats.find_by!(role: "challenger").player_id), duel:, winner:).value!
  end
end
