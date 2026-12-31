module Game
  # The season duel ladder: the best ratings first, the earliest to reach a rating ahead of those who tie it later.
  module SeasonRanking
    Row = Data.define(:rank, :player_id, :rating, :wins, :losses, :draws)

    def self.top(limit: 50, season: DuelRules.arena::SEASON)
      ladder(season).limit(limit).each_with_index.map { |rating, index| row(rating, index + 1) }
    end

    def self.of(player, season: DuelRules.arena::SEASON)
      rating = ArenaRating.find_by(player_id: player.id, season:)
      return Row.new(rank: nil, player_id: player.id, rating: ArenaRating::STARTING, wins: 0, losses: 0, draws: 0) unless rating

      ahead = ranked(season).where("rating > :rating OR (rating = :rating AND updated_at < :at)", rating: rating.rating, at: rating.updated_at).count
      row(rating, ahead + 1)
    end

    def self.ladder(season) = ranked(season).order(rating: :desc, updated_at: :asc, id: :asc)

    def self.ranked(season) = ArenaRating.where(season:, player_id: Accounts::PlayerDirectory.call.in_good_standing.select(:id))
    private_class_method :ladder, :ranked

    def self.row(rating, rank)
      Row.new(rank:, player_id: rating.player_id, rating: rating.rating, wins: rating.wins, losses: rating.losses, draws: rating.draws)
    end
    private_class_method :row
  end
end
