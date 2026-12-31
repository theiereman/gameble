module Game
  # Moves both players' season ratings once a season duel between two players ends; a practice duel is not rated.
  class RateSeasonDuel < ApplicationOperation
    SCORES = { "challenger" => { challenger: 1.0, opponent: 0.0 }, "opponent" => { challenger: 0.0, opponent: 1.0 },
               "draw" => { challenger: 0.5, opponent: 0.5 } }.freeze

    def call(duel_id:)
      transaction do
        duel = step rateable(Duel.lock.find_by(id: duel_id))
        season = DuelRules.arena::SEASON
        ratings = step rated_seats(duel, season)
        before = ratings.transform_values(&:rating)
        changes = moved(ratings, SCORES.fetch(duel.result))
        note_on_seats(duel, before, ratings)
        duel.update!(rated_at: Time.current)
        step publish(ArenaRatingsChanged.new(data: { duel_id: duel.id, season:, changes: changes.transform_keys(&:to_s) }),
          stream_name: Operation.stream_name(ratings.fetch(:challenger).player_id))
        changes
      end
    end

    private

    def rateable(duel)
      return Failure(:duel_not_found) unless duel
      return Failure(:not_rated) if duel.rated_at || duel.practice? || !duel.arena? || duel.state != "finished" || !SCORES.key?(duel.result)

      Success(duel)
    end

    def rated_seats(duel, season)
      players = DuelRules.arena::ROLES.to_h { |role| [ role, duel.seats.find { it.role == role.to_s }&.player_id ] }
      return Failure(:not_rated) if players.values.any?(&:nil?) || tied?(duel, players)

      ArenaRating.insert_all(players.values.map { { player_id: it, season: } }, unique_by: %i[player_id season])
      locked = ArenaRating.where(season:, player_id: players.values).order(:player_id).lock.index_by(&:player_id)
      Success(players.transform_values { locked.fetch(it) })
    end

    def tied?(duel, players)
      challenger = duel.seats.find { it.role == "challenger" }.player_id
      MarketPort.tied_accounts(Accounts::PlayerById.call(challenger)).include?(players.fetch(:opponent))
    end

    def moved(ratings, scores)
      before = ratings.transform_values { [ it.rating, it.games ] }
      ratings.to_h do |role, rating|
        other = before.fetch(DuelRules.arena.other(role)).first
        score = scores.fetch(role)
        change = SeasonElo.change(rating: rating.rating, other:, score:, games: rating.games)
        rating.update!(rating: rating.rating + change, **tally(rating, score))
        [ role, change ]
      end
    end

    def note_on_seats(duel, before, ratings)
      duel.seats.each do |seat|
        role = seat.role.to_sym
        seat.update!(rating_before: before.fetch(role), rating_after: ratings.fetch(role).rating)
      end
    end

    def tally(rating, score)
      return { wins: rating.wins + 1 } if score == 1.0
      return { losses: rating.losses + 1 } if score.zero?

      { draws: rating.draws + 1 }
    end
  end
end
