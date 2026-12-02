module Game
  module DuelCapsule
    GRANTED = "granted".freeze
    ALREADY_WON_TODAY = "already_won_today".freeze

    INDEX = "index_game_packs_one_duel_pack_per_day".freeze

    def self.award(duel, seats, after, now, random: SecureRandom)
      return if duel.practice? || after.ending == :removed || after.winner == :draw

      winner = Accounts::Player.find_by(id: seats.fetch(after.winner).player_id)
      return if winner.nil? || winner.removed?

      pool = DrawPool.current
      return if pool.nil?

      grant(winner, pool, now, random) ? GRANTED : ALREADY_WON_TODAY
    end

    def self.grant(player, pool, now, random)
      row = Pack.row(player_id: player.id, kind: :duel, season_id: pool.season_id, available_at: now,
        card_season_ids: Draw.pack(odds: DrawOdds::DUEL, size: Pack::DUEL_SIZE, random:, pool:))
      Pack.insert(row.merge(duel_day: DailyBonusClaim.day_of(now)), unique_by: INDEX).rows.any?
    end

    private_class_method :grant
  end
end
