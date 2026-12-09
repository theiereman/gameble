# One Rails Event Store client for the whole app. Operations publish
# through ApplicationOperation#publish, inside their own transaction.
#
# Handlers subscribed here run synchronously, inside the publishing
# transaction: a handler that raises rolls the operation back.
Rails.configuration.to_prepare do
  # The gem's default request metadata also records the client's IP address on every event.
  dispatcher = RubyEventStore::ComposedDispatcher.new(
    RailsEventStore::AfterCommitDispatcher.new(scheduler: RailsEventStore::ActiveJobScheduler.new(serializer: RubyEventStore::Serializers::YAML)),
    EventHandling::Scheduler.new
  )
  event_store = RailsEventStore::JSONClient.new(
    message_broker: RubyEventStore::Broker.new(subscriptions: RubyEventStore::Subscriptions.new, dispatcher:),
    request_metadata: ->(env) { { request_id: ActionDispatch::Request.new(env).uuid } }
  )

  # A new player's bank is filled within the sign-up.
  event_store.subscribe(Game::Handlers::PlayerRegistered, to: [ Accounts::PlayerRegistered ])
  # Handlers run in subscription order: PlayerStream reads the ties the PlayerDeleted and PlayerBanned handlers drop,
  # and the trade partners before the VisibilityChanged handler cancels the trades.
  event_store.subscribe(PlayerStream, to: PlayerStream::CUT_OFF_EVENTS + PlayerStream::PRIVACY_EVENTS)
  # A deleted account's game is released within the deletion.
  event_store.subscribe(Game::Handlers::PlayerDeleted, to: [ Accounts::PlayerDeleted ])
  # The market's rows of the deleted player go once the game is released, and the wanted rows are rebuilt empty.
  event_store.subscribe(Game::Market::Handlers::ReleasePlayerMarket, to: [ Accounts::PlayerDeleted ])
  event_store.subscribe(Game::Handlers::PlayerBanned, to: [ Accounts::PlayerBanned ])
  event_store.subscribe(Game::Market::Handlers::RefreshWantedAfterUnban, to: [ Accounts::PlayerUnbanned ])
  event_store.subscribe(Game::Handlers::VisibilityChanged, to: [ Accounts::VisibilityChanged ])
  # The duels and pots those handlers settled reach their subscribers once the handlers have run, read from the rows they left.
  event_store.subscribe(Game::Handlers::RemovalFollowUps, to: Game::Handlers::RemovalFollowUps::EVENTS)
  event_store.subscribe(Game::Market::Handlers::RefreshWantedAfterRemoval, to: Game::Market::Handlers::RefreshWantedAfterRemoval::EVENTS)
  event_store.subscribe(RemovalNotices, to: RemovalNotices::EVENTS)
  # A player who turns the Steam library sync off has the set and its games erased within the change.
  event_store.subscribe(Game::Handlers::SteamLibrarySyncChanged, to: [ Accounts::SteamLibrarySyncChanged ])
  event_store.subscribe(Game::Market::Handlers::EraseLibraryWanted, to: [ Accounts::SteamLibrarySyncChanged ])
  # Players left without a bank get one when a season is published.
  event_store.subscribe(Game::Handlers::SeasonPublished, to: [ Catalog::SeasonPublished ])
  event_store.subscribe(Game::Market::Handlers::RebuildWantedAfterSeason, to: [ Catalog::SeasonPublished ])
  # A card's new art or title renders its preview images again, once the change commits.
  event_store.subscribe(CardShareImage::Refresh, to: CardShareImage::Refresh::EVENTS)

  # Every opening counts toward the weekly goal.
  event_store.subscribe(Game::Handlers::PackOpened, to: [ Game::PackOpened ])
  # The notable pulls of an opening go to the activity feed.
  event_store.subscribe(Game::Handlers::PackOpenedFeed, to: [ Game::PackOpened ])
  event_store.subscribe(Game::Handlers::CardRepostedFeed, to: [ Game::CardReposted ])
  event_store.subscribe(Game::Handlers::WeeklyVerdictFeed, to: [ Game::WeeklyVerdictReached ])
  event_store.subscribe(Game::Handlers::TradeAccepted, to: [ Game::TradeAccepted ])
  event_store.subscribe(Game::Handlers::GoalsReached, to: Game::Handlers::GoalsReached::EVENTS)
  event_store.subscribe(Game::Market::Handlers::DropReachedGoals, to: Game::Market::Handlers::DropReachedGoals::EVENTS)
  # Each player an event names has their wanted rows rebuilt by a job once it commits, never within the request.
  event_store.subscribe(Game::Market::Handlers::WantedRefresh, to: Game::Market::Handlers::WantedRefresh::EVENTS)
  event_store.subscribe(Game::Handlers::SetTierFeed, to: Game::Handlers::SetTierFeed::EVENTS)
  event_store.subscribe(Game::Handlers::Achievements, to: Game::Handlers::Achievements::EVENTS.keys)
  event_store.subscribe(Game::Market::Handlers::GrantAchievements, to: Game::Market::Handlers::GrantAchievements::EVENTS)
  # A first deck of eight fieldable games is built by a job once the commit that gave the cards lands.
  event_store.subscribe(Game::Handlers::GameDecks, to: Game::Handlers::GameDecks::EVENTS.keys)
  event_store.subscribe(Game::Market::Handlers::CreateGameDecks, to: Game::Market::Handlers::CreateGameDecks::EVENTS)
  event_store.subscribe(Game::Handlers::CardBacks, to: Game::Handlers::CardBacks::EVENTS.keys)
  event_store.subscribe(Game::Market::Handlers::SaleFeed, to: Game::Market::Handlers::SaleFeed::EVENTS)
  event_store.subscribe(Game::Market::Handlers::OutbidNotices, to: [ Game::Market::BidPlaced ])
  event_store.subscribe(Game::Market::Handlers::OutcomeNotices, to: [ Game::Market::AuctionSold, Game::Market::AuctionUnsold ])
  event_store.subscribe(Game::Market::Handlers::RemovalNotices, to: [ Game::Market::LeadVoided, Game::Market::ListingWithdrawn ])
  # A card listed on the market is noticed by the players whose goals miss it, before PlayerStream refreshes their bell.
  event_store.subscribe(Game::Market::Handlers::WantedNotices, to: [ Game::Market::CardListed, Game::Market::WantedChoicesApplied ])
  # An order's owner hears of its serving or expiry, and a listing above it is forgotten once the listing or the order ends.
  event_store.subscribe(Game::Market::Handlers::OrderNotices, to: Game::Market::Handlers::OrderNotices::EVENTS)
  event_store.subscribe(LiveStream, to: LiveStream::EVENTS)
  event_store.subscribe(ReactionStream, to: ReactionStream::EVENTS)
  event_store.subscribe(Game::Handlers::PlayerActivity, to: Game::Handlers::PlayerActivity::EVENTS.keys)
  # A player's first reaction to an entry is recorded once, and only then do the entry's owners hear of it.
  event_store.subscribe(->(event) { PlayerStream.reacted(Game::Handlers::ReactionNotices.call(event)) }, to: [ Game::FeedEntryReacted ])

  event_store.subscribe(PlayerStream, to: PlayerStream::EVENTS)
  event_store.subscribe(DuelStream, to: DuelStream::EVENTS)
  event_store.subscribe(ListingStream, to: ListingStream::EVENTS)
  event_store.subscribe(ArchiveStream, to: ArchiveStream::EVENTS)
  event_store.subscribe(PushNotices, to: PushNotices::EVENTS)
  # A deferred duel's challenge, turn, reminder and end reach the player's phone; a live duel's never do.
  event_store.subscribe(DuelPushNotice, to: DuelPushNotice::EVENTS)
  # Every market line of the bell that is not a wanted card also reaches the player's phone.
  event_store.subscribe(MarketPushNotice, to: MarketPushNotice::EVENTS)
  # A player whose standard reserve has filled up again hears of it once, on their phone.
  event_store.subscribe(ReserveFullNotice, to: ReserveFullNotice::EVENTS)
  # A player hears on their phone of a card their goals miss going on sale, at most once an hour.
  event_store.subscribe(WantedCardNotice, to: WantedCardNotice::EVENTS)

  # What happens in the game is counted for Sentry once its transaction commits; no player is named.
  event_store.subscribe(Game::Handlers::Metrics, to: Game::Handlers::Metrics::EVENTS)
  event_store.subscribe(Game::Market::Handlers::CountMarketEvents, to: Game::Market::Handlers::CountMarketEvents::EVENTS)

  Rails.configuration.event_store = event_store
end
