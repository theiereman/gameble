module Game
  # What the core does when events happen. Handlers run in subscription order, so the event store subscribes each
  # section between the ones it has to follow and precede, within the same transaction.
  module Subscriptions
    SECTIONS = {
      registration: { Handlers::PlayerRegistered => [ Accounts::PlayerRegistered ] },
      deletion: { Handlers::PlayerDeleted => [ Accounts::PlayerDeleted ] },
      ban: { Handlers::PlayerBanned => [ Accounts::PlayerBanned ], Handlers::PlayerUnbanned => [ Accounts::PlayerUnbanned ] },
      removals: {
        Handlers::VisibilityChanged => [ Accounts::VisibilityChanged ],
        Handlers::RemovalFollowUps => Handlers::RemovalFollowUps::EVENTS
      },
      shared_goals: { Handlers::SharedGoals => Handlers::SharedGoals::EVENTS },
      library: { Handlers::SteamLibrarySyncChanged => [ Accounts::SteamLibrarySyncChanged ] },
      season: { Handlers::SeasonPublished => [ Catalog::SeasonPublished ] },
      play: {
        Handlers::PackOpened => [ Game::PackOpened ],
        Handlers::PackOpenedFeed => [ Game::PackOpened ],
        Handlers::CardRepostedFeed => [ Game::CardReposted ],
        Handlers::WeeklyVerdictFeed => [ Game::WeeklyVerdictReached ],
        Handlers::Promotions => [ Game::MemberGraded ],
        Handlers::ReorganisationFeed => [ Game::ServicesReorganised ],
        Handlers::Nominations => [ Game::SeatsAwarded ],
        Handlers::TradeAccepted => [ Game::TradeAccepted ],
        Handlers::SeasonRatings => [ Game::DuelFinished ],
        Handlers::GoalsReached => Handlers::GoalsReached::EVENTS
      },
      progress: {
        Handlers::SetTierFeed => Handlers::SetTierFeed::EVENTS,
        Handlers::Achievements => Handlers::Achievements::EVENTS.keys,
        Handlers::Missions => Handlers::Missions::EVENTS
      },
      decks: { Handlers::GameDecks => Handlers::GameDecks::EVENTS.keys },
      card_backs: { Handlers::CardBacks => Handlers::CardBacks::EVENTS.keys },
      activity: { Handlers::PlayerActivity => Handlers::PlayerActivity::EVENTS.keys },
      squads: {
        Handlers::SquadNameCheck => Handlers::SquadNameCheck::EVENTS,
        Handlers::SquadNameNotices => Handlers::SquadNameNotices::EVENTS,
        Handlers::SquadWarNotices => Handlers::SquadWarNotices::EVENTS,
        Handlers::WarCapsules => Handlers::WarCapsules::EVENTS
      },
      metrics: { Handlers::Metrics => Handlers::Metrics::EVENTS }
    }.freeze
    private_constant :SECTIONS

    def self.subscribe(event_store, section)
      SECTIONS.fetch(section).each { |handler, events| event_store.subscribe(handler, to: events) }
    end

    # The block delivers the notices to the entry's owners, which only the web layer can do.
    def self.subscribe_reaction_notices(event_store, &deliver)
      event_store.subscribe(->(event) { deliver.call(Handlers::ReactionNotices.call(event)) }, to: [ Game::FeedEntryReacted ])
    end

    # The block tells the referrers who have just earned a capsule, which only the web layer can do.
    def self.subscribe_referral_notices(event_store, &deliver)
      event_store.subscribe(->(event) { deliver.call(Handlers::Referrals.call(event)) }, to: [ Game::PackOpened ])
    end
  end
end
