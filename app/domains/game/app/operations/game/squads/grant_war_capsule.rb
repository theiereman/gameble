module Game
  module Squads
    # One war capsule for a winning roster member, once: a rerun, a member who left, and a banned or deleted player get nothing.
    class GrantWarCapsule < Operation
      def initialize(random: SecureRandom)
        super()
        @random = random
      end

      def call(player:, war:, now: Time.current)
        return Success(nil) if player.nil? || player.banned? || player.deleted?

        transaction do
          step lock_bank(player)
          member = roster_row(player, war)
          next nil unless member && eligible?(member)

          pool = step published_pool
          pack = Pack.create!(Pack.row(player_id: player.id, kind: :war, season_id: pool.season_id, available_at: now,
            card_season_ids: RewardDraw.cards(pool:, size: Pack::WAR_SIZE, odds: DrawOdds::WAR, random: @random)))
          member.update!(capsule_pack_id: pack.id)
          step publish(WarCapsuleGranted.new(data: { player_id: player.id, pack_id: pack.id, war_token: war.token }),
            stream_name: stream_name(player.id))
          pack
        end
      end

      private

      def roster_row(player, war)
        SquadWarMember.lock.find_by(player_id: player.id, side_id: war.winner_side_id)
      end

      def eligible?(member) = member.left_at.nil? && member.capsule_pack_id.nil?

      def published_pool
        pool = DrawPool.current
        pool ? Success(pool) : Failure(:no_season)
      end
    end
  end
end
