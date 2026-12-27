module PlayerStream
  TRADE_EVENTS = [
    Game::TradeProposed, Game::TradeCountered, Game::TradeAccepted,
    Game::TradeDeclined, Game::TradeCancelled, Game::TradeExpired
  ].freeze
  INVITATION_EVENTS = [ Game::InvitationSent, Game::InvitationAccepted, Game::InvitationCancelled, Game::InvitationIgnored ].freeze
  FRIENDSHIP_EVENTS = [ Game::FriendRemoved ].freeze
  SQUAD_EVENTS = [ Game::SquadCreated, Game::SquadJoined, Game::SquadLeft, Game::SquadLeadershipHandedOver ].freeze
  SQUAD_CHANGE_EVENTS = [
    Game::SquadMemberRemoved, Game::SquadRenamed, Game::SquadCrestSet, Game::SquadVisibilityChanged,
    Game::SquadInvitationSent, Game::SquadInvitationAnswered
  ].freeze
  WAR_EVENTS = [ Game::SquadWarStarted, Game::SquadWarSettled ].freeze
  PROFILE_EVENTS = [ Game::ProfileTitleChosen, Game::ShowcaseCardAdded, Game::ShowcaseCardMoved, Game::ShowcaseCardRemoved ].freeze
  LIBRARY_EVENTS = [ Game::LibrarySetSynced, Game::LibrarySetMarkedPrivate ].freeze
  GOAL_REWARD_EVENTS = [ Game::GoalRewardGranted, Game::GoalRewardClaimed ].freeze
  SEEN_EVENTS = [ Game::TradeSeen ].freeze
  MESSAGE_EVENTS = [ Game::MessagePosted ].freeze
  THREAD_READ_EVENTS = [ Game::ThreadRead ].freeze
  BALANCE_EVENTS = [
    Game::Market::CardsEntrusted, Game::Market::CardListed, Game::Market::AuctionSold, Game::Market::AuctionUnsold, Game::Market::ListingWithdrawn,
    Game::Market::BidPlaced, Game::Market::OrderPlaced, Game::Market::OrderRepriced, Game::Market::OrderCancelled, Game::Market::OrderExpired, Game::Market::OrderWithdrawn,
    Game::Market::OrderServed, Game::Market::WantedChoicesApplied, Game::Market::ArchivePurchased, Game::SlotBought
  ].freeze
  MARKET_EVENTS = [ Game::Market::LeadVoided, Game::Market::ListingCancelled ].freeze
  DUEL_KINDS = {
    Game::DuelChallengeSent => "sent", Game::DuelChallengeAccepted => "accepted", Game::DuelChallengeLapsed => "lapsed",
    Game::DuelChallengeRefused => "refused", Game::DuelChallengeCancelled => "cancelled", Game::DuelFinished => "finished"
  }.freeze
  DUEL_KINDS_BY_ENDING = { finished: "finished", lapsed: "lapsed", cancelled: "cancelled" }.freeze
  DUEL_EVENTS = DUEL_KINDS.keys.freeze
  DUEL_TURN_EVENTS = [ Game::DuelCardsPlaced, Game::DuelTurnRevealed, Game::DuelTurnReminded ].freeze
  EVENTS = (TRADE_EVENTS + SEEN_EVENTS + MESSAGE_EVENTS + THREAD_READ_EVENTS + INVITATION_EVENTS + FRIENDSHIP_EVENTS + SQUAD_EVENTS + SQUAD_CHANGE_EVENTS + WAR_EVENTS +
    PROFILE_EVENTS + LIBRARY_EVENTS + GOAL_REWARD_EVENTS +
    [ Game::AchievementUnlocked, Game::AchievementClaimed, Game::CardBackUnlocked, Game::DailyBonusCollected, Game::DailyPixelCapsuleCollected, Game::WarCapsuleGranted,
      Game::MissionCompleted, Game::MissionCapsulesCollected, Game::ReferralCapsulesCollected ] + BALANCE_EVENTS + MARKET_EVENTS +
    DUEL_EVENTS + DUEL_TURN_EVENTS).freeze
  CUT_OFF_EVENTS = [ Accounts::PlayerDeleted, Accounts::PlayerBanned ].freeze
  PRIVACY_EVENTS = [ Accounts::VisibilityChanged ].freeze

  BATCHES = :player_stream_batches
  BATCH = AfterCommitBatch.new(BATCHES) { |notices| PlayerStreamJob.perform_later(notices) }

  class << self
    def streamables(player, locale = I18n.locale)
      [ player.stream_key, locale.to_s ]
    end

    def broadcast(player, locale, partial:, locals:)
      content = I18n.with_locale(locale) { ApplicationController.render(partial:, formats: [ :turbo_stream ], locals:) }
      Turbo::StreamsChannel.broadcast_stream_to(*streamables(player, locale), content:)
    end

    def name(player, locale)
      streamables(player, locale).join(":")
    end

    def names(player)
      I18n.available_locales.map { name(player, it) }
    end

    def call(event)
      BATCH.add(notices(event))
    end

    def removed(aftermath)
      BATCH.add(aftermath.endings.flat_map do |ending|
        duel_notices_of(DUEL_KINDS_BY_ENDING.fetch(ending.kind), ending.data, %w[challenger opponent]) +
          (ending.finished? ? capsule_notices(ending.data) : [])
      end)
    end

    def reacted(owner_ids)
      BATCH.add(owner_ids.map { reactions_notice(it) })
    end

    def referral_earned(referrer_ids)
      BATCH.add(referrer_ids.map { friends_notice(it) })
    end

    def notices(event)
      data = event.data
      case event
      when *TRADE_EVENTS
        [ data[:proposer_id], data[:recipient_id] ].map { trades_notice(it) }
      when *SEEN_EVENTS
        [ trades_notice(data[:player_id]) ]
      when *MESSAGE_EVENTS
        data[:player_ids].map { { player_id: it, message: data[:message_token] }.merge(it == data[:author_id] ? {} : { topic: "conversations" }) }
      when *THREAD_READ_EVENTS
        [ { player_id: data[:player_id], topic: "conversations" } ]
      when Game::DuelFinished
        duel_notices(event) + capsule_notices(data)
      when *DUEL_EVENTS
        duel_notices(event)
      when *DUEL_TURN_EVENTS
        turn_notices(event)
      when Game::InvitationAccepted
        [ friends_notice(data[:sender_id]).merge(friend_id: data[:recipient_id]), friends_notice(data[:recipient_id]) ]
      when Game::InvitationSent, Game::InvitationCancelled
        [ data[:sender_id], data[:recipient_id] ].map { friends_notice(it) }
      when Game::InvitationIgnored
        [ friends_notice(data[:recipient_id]) ]
      when Game::FriendRemoved
        former_friends_notices(data)
      when *SQUAD_EVENTS
        data[:player_ids].uniq.flat_map { [ friends_notice(it), squads_notice(it), profile_notice(it) ] }
      when *SQUAD_CHANGE_EVENTS
        data[:player_ids].uniq.flat_map { [ squads_notice(it), profile_notice(it) ] }
      when *WAR_EVENTS
        Game::Squads::WarRoster.player_ids(data[:war_token]).map { squads_notice(it) }
      when *PROFILE_EVENTS
        [ profile_notice(data[:player_id]) ]
      when *LIBRARY_EVENTS
        [ { player_id: data[:player_id], topic: "library" } ]
      when *GOAL_REWARD_EVENTS
        [ { player_id: data[:player_id], topic: "rewards" } ]
      when Game::AchievementUnlocked
        data[:retroactive] ? [] : [ { player_id: data[:player_id], achievement: data[:achievement], topic: "rewards" } ]
      when Game::AchievementClaimed
        [ { player_id: data[:player_id], claimed: true, topic: "rewards" } ]
      when Game::CardBackUnlocked
        data[:retroactive] ? [] : [ { player_id: data[:player_id], card_back: data[:back] } ]
      when Game::MissionCompleted
        [ { player_id: data[:player_id], mission: data[:mission], period_start: data[:period_start], topic: "bank" } ]
      when Game::DailyBonusCollected, Game::DailyPixelCapsuleCollected, Game::WarCapsuleGranted, Game::MissionCapsulesCollected
        [ { player_id: data[:player_id], topic: "bank" } ]
      when Game::ReferralCapsulesCollected
        [ { player_id: data[:player_id], topic: "bank" }, friends_notice(data[:player_id]) ]
      when Game::Market::CardListed
        owners = Game::Market::ConvertedOrders.owner_ids(data)
        balance_notices([ data[:seller_id], *owners ]) + market_notices(Game::Market::WantedNoticePlayers.call(data[:listing_id]) + owners)
      when Game::Market::AuctionSold
        balance_notices(data.values_at(:seller_id, :winner_id)) + market_notices(data.values_at(:winner_id, :seller_id) + bidders_of(data))
      when Game::Market::BidPlaced
        balance_notices(data.values_at(:bidder_id, :outbid_player_id)) + bid_market_notices(data)
      when Game::Market::AuctionUnsold
        balance_notices([ data[:seller_id] ]) + market_notices([ data[:seller_id] ] + bidders_of(data))
      when Game::Market::ListingWithdrawn
        balance_notices(data.values_at(:seller_id, :leader_id)) + market_notices(bidders_of(data))
      when Game::Market::LeadVoided
        balance_notices([ data[:leader_id] ]) + market_notices([ data[:seller_id] ])
      when Game::Market::ListingCancelled
        market_notices(bidders_of(data))
      when Game::Market::OrderServed
        balance_notices(data.values_at(:buyer_id, :seller_id)) + market_notices([ data[:buyer_id] ])
      when Game::Market::OrderExpired
        [ balance_notice(data[:player_id]) ] + market_notices([ data[:player_id] ])
      when Game::Market::WantedChoicesApplied
        buyer_ids = Game::Market::WantedChoicesApplied.buyer_ids(data)
        owners = Game::Market::ConvertedOrders.owner_ids(data)
        balance_notices([ data[:seller_id] ] + buyer_ids + owners) + market_notices(buyer_ids + owners + Game::Market::WantedNoticePlayers.call(data[:listing_ids]))
      when *BALANCE_EVENTS
        [ balance_notice(data[:player_id]) ]
      when Accounts::PlayerBanned
        counterparts_notices(data[:player_id]) + conversations_notices(data[:player_id])
      when Accounts::PlayerDeleted
        counterparts_notices(data[:player_id])
      when Accounts::VisibilityChanged
        data[:visibility] == "private" ? [ trades_notice(data[:player_id]) ] + trade_partners_notices(data[:player_id]) : []
      else
        []
      end
    end

    private

    def duel_notices(event)
      roles = event.is_a?(Game::DuelChallengeRefused) ? %w[opponent] : %w[challenger opponent]
      duel_notices_of(DUEL_KINDS.fetch(event.class), event.data, roles)
    end

    def duel_notices_of(kind, data, roles)
      seats = { "challenger" => data[:challenger_id], "opponent" => data[:opponent_id] }.slice(*roles)
      notices = seats.filter_map do |role, player_id|
        { player_id:, topic: "duels", duel_id: data[:duel_id], kind:, role: } if player_id
      end
      notices + (data[:trade_id] ? seats.values.compact.map { trades_notice(it) } : [])
    end

    def turn_notices(event)
      duel = duel_of(event.data)
      return [] unless duel&.deferred? && duel.lanes?

      roles = turn_roles(duel, event)
      duel.seats.filter_map { duels_notice(it.player_id) if it.player_id && roles.include?(it.role) }
    end

    def turn_roles(duel, event)
      case event
      when Game::DuelCardsPlaced then [ event.data[:role] ]
      when Game::DuelTurnReminded then Game::DeferredDuels.awaited_roles(duel)
      else %w[challenger opponent]
      end
    end

    def capsule_notices(data)
      duel = duel_of(data)
      return [] unless duel&.capsule == Game::DuelCapsule::GRANTED

      [ { player_id: data[:"#{duel.result}_id"], topic: "bank", capsules: true } ]
    end

    def duel_of(data) = Game::DuelsById.call([ data[:duel_id] ]).first

    def duels_notice(player_id) = { player_id:, topic: "duels" }

    def trades_notice(player_id) = { player_id:, topic: "trades" }

    def balance_notice(player_id) = { player_id:, balance: true }

    def balance_notices(player_ids) = player_ids.compact.uniq.map { balance_notice(it) }

    def bidders_of(data) = Game::Market::ListingBidders.call(data[:listing_id])

    def market_notices(player_ids) = player_ids.compact.uniq.map { { player_id: it, topic: "market" } }

    def bid_market_notices(data)
      outbid_id = data[:outbid_player_id]
      outbid = outbid_id && outbid_id != data[:bidder_id] ? [ { player_id: outbid_id, topic: "market", outbid_listing_id: data[:listing_id] } ] : []
      outbid + market_notices([ data[:bidder_id] ])
    end

    def friends_notice(player_id) = { player_id:, topic: "friends" }

    def squads_notice(player_id) = { player_id:, topic: "squads" }

    def profile_notice(player_id) = { player_id:, topic: "profile" }

    def reactions_notice(player_id) = { player_id:, topic: "reactions" }

    def former_friends_notices(data)
      pair = [ data[:player_id], data[:friend_id] ]
      notices = pair.map { friends_notice(it) }
      data[:trade_ids].empty? ? notices : notices + pair.map { trades_notice(it) }
    end

    def counterparts_notices(player_id)
      counterparts = counterparts_of(player_id)
      counterparts[:trades].uniq.map { trades_notice(it) } + counterparts[:friends].map { friends_notice(it) }
    end

    def conversations_notices(player_id)
      counterparts_of(player_id)[:trades].uniq.map { { player_id: it, topic: "conversations" } }
    end

    def trade_partners_notices(player_id)
      counterparts_of(player_id)[:trades].uniq.map { trades_notice(it) }
    end

    def counterparts_of(player_id)
      player = Accounts::PlayerById.call(player_id)
      player ? Game::Counterparts.call(player) : { trades: [], friends: [] }
    end
  end
end
