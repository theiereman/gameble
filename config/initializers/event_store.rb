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
  Game::Subscriptions.subscribe(event_store, :registration)
  # Handlers run in subscription order: PlayerStream reads the ties the PlayerDeleted and PlayerBanned handlers drop,
  # and the trade partners before the VisibilityChanged handler cancels the trades.
  event_store.subscribe(PlayerStream, to: PlayerStream::CUT_OFF_EVENTS + PlayerStream::PRIVACY_EVENTS)
  # A deleted account's game is released within the deletion.
  Game::Subscriptions.subscribe(event_store, :deletion)
  # The market's rows of the deleted player go once the game is released.
  Game::Market::Subscriptions.subscribe(event_store, :release)
  Game::Subscriptions.subscribe(event_store, :ban)
  Game::Market::Subscriptions.subscribe(event_store, :unban)
  # The duels and pots those handlers settled reach their subscribers once the handlers have run, read from the rows they left.
  Game::Subscriptions.subscribe(event_store, :removals)
  Game::Subscriptions.subscribe(event_store, :shared_goals)
  Game::Market::Subscriptions.subscribe(event_store, :removal)
  event_store.subscribe(RemovalNotices, to: RemovalNotices::EVENTS)
  # A player who turns the Steam library sync off has the set and its games erased within the change.
  Game::Subscriptions.subscribe(event_store, :library)
  Game::Market::Subscriptions.subscribe(event_store, :library)
  # Players left without a bank get one when a season is published.
  Game::Subscriptions.subscribe(event_store, :season)
  Game::Market::Subscriptions.subscribe(event_store, :season)
  # A card's new art or title renders its preview images again, once the change commits.
  event_store.subscribe(CardShareImage::Refresh, to: CardShareImage::Refresh::EVENTS)

  # Every opening counts toward the weekly goal, and its notable pulls go to the activity feed.
  Game::Subscriptions.subscribe(event_store, :play)
  Game::Market::Subscriptions.subscribe(event_store, :goals)
  # Each player an event names has their wanted rows rebuilt by a job once it commits, never within the request.
  Game::Market::Subscriptions.subscribe(event_store, :wanted_refresh)
  Game::Subscriptions.subscribe(event_store, :progress)
  Game::Market::Subscriptions.subscribe(event_store, :achievements)
  Game::Market::Subscriptions.subscribe(event_store, :missions)
  # A first deck of eight fieldable games is built by a job once the commit that gave the cards lands.
  Game::Subscriptions.subscribe(event_store, :decks)
  Game::Market::Subscriptions.subscribe(event_store, :decks)
  Game::Subscriptions.subscribe(event_store, :card_backs)
  Game::Market::Subscriptions.subscribe(event_store, :sales)
  Game::Market::Subscriptions.subscribe(event_store, :notices)
  event_store.subscribe(LiveStream, to: LiveStream::EVENTS)
  event_store.subscribe(ReactionStream, to: ReactionStream::EVENTS)
  Game::Subscriptions.subscribe(event_store, :activity)
  # A squad name is screened once the commit that set it lands, and its leader hears when it is hidden or refused.
  Game::Subscriptions.subscribe(event_store, :squads)
  # A player's first reaction to an entry is recorded once, and only then do the entry's owners hear of it.
  Game::Subscriptions.subscribe_reaction_notices(event_store) { PlayerStream.reacted(it) }
  # A newcomer's first opening earns their referrer a capsule, which the referrer's bell announces.
  Game::Subscriptions.subscribe_referral_notices(event_store) { PlayerStream.referral_earned(it) }

  # What awaits staff changes with these events: each staff account has the count sent again once the change commits.
  event_store.subscribe(StaffQueueStream, to: StaffQueueStream::EVENTS)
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

  # The PiCoins of a bought slot are destroyed within the purchase.
  Game::Market::Subscriptions.subscribe(event_store, :slots)

  # What happens in the game is counted for Sentry once its transaction commits; no player is named.
  Game::Subscriptions.subscribe(event_store, :metrics)
  Game::Market::Subscriptions.subscribe(event_store, :metrics)

  Rails.configuration.event_store = event_store
end
