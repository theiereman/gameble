module Game
  class RecordReferral < Operation
    def call(player:, referrer_token:, now: Time.current)
      player = step require_player(player)
      referrer = step referrer_of(player, referrer_token)

      transaction do
        step lock_bank(player)
        step unreferred(player)
        step newcomer(player, now)
        referral = Referral.create!(referrer_id: referrer.id, referee_id: player.id)
        step publish(ReferralRecorded.new(data: { referrer_id: referrer.id, referee_id: player.id }), stream_name: stream_name(player.id))
        referral
      end
    end

    private

    def referrer_of(player, token)
      referrer = Accounts::PlayerByToken.call(token)
      return Failure(:unknown_player) if referrer.nil? || referrer.removed?

      referrer.id == player.id ? Failure(:own_link) : Success(referrer)
    end

    def newcomer(player, now)
      joined_lately = player.created_at > now - Referral::NEWCOMER_WINDOW
      joined_lately && !Pack.where(player_id: player.id).where.not(opened_at: nil).exists? ? Success() : Failure(:not_a_newcomer)
    end

    def unreferred(player)
      Referral.exists?(referee_id: player.id) ? Failure(:already_referred) : Success()
    end
  end
end
