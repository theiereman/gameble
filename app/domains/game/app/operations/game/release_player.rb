module Game
  class ReleasePlayer < Operation
    def initialize(drop_friends_and_trades: DropFriendsAndTrades::Silent.new, lose_by_removal: LoseByRemoval::Silent.new)
      super()
      @drop_friends_and_trades = drop_friends_and_trades
      @lose_by_removal = lose_by_removal
    end

    def call(player:)
      player = step require_account(player)

      transaction do
        TradeLocks.players(*LoseByRemoval.counterpart_ids(player))
        step @drop_friends_and_trades.call(player:)
        stake_ids = own_stake_ids(player)
        step @lose_by_removal.call(player:)
        DuelStake.where(id: stake_ids).delete_all
        step ReleaseDuelSeats.new.call(player:)
        SquadInvitation.where(inviter_id: player.id).or(SquadInvitation.where(invitee_id: player.id)).delete_all
        SquadExclusion.where(player_id: player.id).delete_all
        SquadNotice.where(player_id: player.id).delete_all
        ConversationRead.where(player_id: player.id).delete_all
        Message.where(author_id: player.id).delete_all
        DuelNotice.where(player_id: player.id).delete_all
        FeedReaction.where(player_id: player.id).delete_all
        ReactionNotice.where(reactor_id: player.id).delete_all
        TradeView.where(player_id: player.id).delete_all
        ProfileVisit.where(viewer_id: player.id).or(ProfileVisit.where(visited_id: player.id)).delete_all
        BellRead.where(player_id: player.id).delete_all
        PersonalMessageView.where(player_id: player.id).delete_all
        FeedEntry.where(player_id: player.id).or(FeedEntry.where(partner_id: player.id)).delete_all
        DailyBonusClaim.where(player_id: player.id).delete_all
        ServiceGrade.where(player_id: player.id).delete_all
        ServiceStanding.where(player_id: player.id).delete_all
        ServiceSnapshot.where(player_id: player.id).delete_all
        PromotionNotice.where(player_id: player.id).delete_all
        ServiceSeat.where(player_id: player.id).update_all(player_id: nil, updated_at: Time.current)
        SeatNotice.where(player_id: player.id).delete_all
        GoalReward.where(player_id: player.id).delete_all
        Referral.where(referrer_id: player.id).delete_all
        Referral.where(referee_id: player.id).update_all(referee_id: nil, updated_at: Time.current)
        FirstDiscovery.where(player_id: player.id).update_all(pack_id: nil, updated_at: Time.current)
        SetTier.where(player_id: player.id).delete_all
        PixelPlay.where(player_id: player.id).delete_all
        SquadWarMember.where(player_id: player.id).update_all(capsule_pack_id: nil)
        MissionCompletion.where(player_id: player.id).delete_all
        Pack.where(player_id: player.id).delete_all
        Fortune.where(player_id: player.id).delete_all
        ShowcaseEntry.where(player_id: player.id).delete_all
        Goal.where(player_id: player.id).delete_all
        CustomSetFollow.where(player_id: player.id).delete_all
        CustomSet.where(player_id: player.id).delete_all
        Deck.where(player_id: player.id).delete_all
        ArenaDeck.where(player_id: player.id).delete_all
        ArenaRating.where(player_id: player.id).delete_all
        CapacitySlot.where(player_id: player.id).delete_all
        Holding.where(player_id: player.id).delete_all
        AchievementUnlock.where(player_id: player.id).delete_all
        AvatarChoice.where(player_id: player.id).delete_all
        WeeklyPioneer.where(player_id: player.id).update_all(player_id: nil, updated_at: Time.current)
        CardBackUnlock.where(player_id: player.id).delete_all
        FriendCode.where(player_id: player.id).delete_all
        PlayerState.where(player_id: player.id).delete_all
        player
      end
    end

    private

    def own_stake_ids(player)
      DuelStake.joins(duel: :seats).where("game_duel_seats.role = game_duel_stakes.side")
        .where(game_duel_seats: { player_id: player.id }).pluck(:id)
    end
  end
end
