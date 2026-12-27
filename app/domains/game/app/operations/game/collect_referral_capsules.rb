module Game
  class CollectReferralCapsules < Operation
    def initialize(random: SecureRandom)
      super()
      @random = random
    end

    def call(player:)
      player = step require_player(player)

      transaction do
        step lock_bank(player)
        waiting = step waiting_of(player)
        pool = step published_pool
        now = Time.current
        packs = waiting.map { grant(it, pool:, now:) }
        step publish(ReferralCapsulesCollected.new(data: { player_id: player.id, pack_ids: packs.map(&:id) }),
          stream_name: stream_name(player.id))
        packs
      end
    end

    private

    def waiting_of(player)
      waiting = Referral.waiting.where(referrer_id: player.id).order(:id).lock.to_a
      waiting.any? ? Success(waiting) : Failure(:referral_none_waiting)
    end

    def published_pool
      pool = DrawPool.current
      pool ? Success(pool) : Failure(:referral_no_season)
    end

    def grant(referral, pool:, now:)
      pack = Pack.create!(Pack.row(player_id: referral.referrer_id, kind: :referral, season_id: pool.season_id, available_at: now,
        card_season_ids: RewardDraw.cards(pool:, random: @random)))
      referral.update!(pack_id: pack.id)
      pack
    end
  end
end
