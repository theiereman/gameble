module Game
  class EndVersionOneDuel < ApplicationOperation
    include DuelSteps

    ENDINGS = { "challenged" => [ "lapsed", DuelChallengeLapsed ], "active" => [ "cancelled", DuelChallengeCancelled ] }.freeze

    def call(token:)
      duel = step version_one(Duel.find_by(token:, rules_version: DuelRules::VERSION))

      transaction do
        duel, seats = lock_duel(duel)
        state, event = step open_ending(duel)
        duel.update!(state:, ended_at: Time.current, move_number: next_move(duel))
        leave(seats)
        step duel_published(event, seats[:challenger], duel, seats)
        release_deleted(seats)
        duel
      end
    end

    class Silent < EndVersionOneDuel
      include Game::Silent
    end

    private

    def version_one(duel) = duel ? Success(duel) : Failure(:not_open_version_one)

    def open_ending(duel)
      ending = ENDINGS[duel.state]
      ending && duel.rules_version == DuelRules::VERSION ? Success(ending) : Failure(:not_open_version_one)
    end

    def stream_name(player_id) = Operation.stream_name(player_id)

    def duel_published(event, seat, duel, seats)
      data = { duel_id: duel.id, challenger_id: seats[:challenger].player_id, opponent_id: seats[:opponent].player_id }
      publish(event.new(data:), stream_name: stream_name(seat.player_id))
    end
  end
end
