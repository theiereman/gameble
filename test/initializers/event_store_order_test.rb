require "test_helper"

# PlayerStream reads the friendships and trades a handler drops or cancels, so it must run before that handler;
# the subscribers of the duels those handlers end read what they left, so they run after.
class EventStoreOrderTest < ActiveSupport::TestCase
  def subscribers(event) = Rails.configuration.event_store.subscribers_for(event)

  {
    Accounts::PlayerDeleted => Game::Handlers::PlayerDeleted,
    Accounts::PlayerBanned => Game::Handlers::PlayerBanned,
    Accounts::VisibilityChanged => Game::Handlers::VisibilityChanged
  }.each do |event, handler|
    test "PlayerStream runs before #{handler.name} on #{event.name}" do
      order = subscribers(event)

      assert_includes order, PlayerStream
      assert_includes order, handler
      assert_operator order.index(PlayerStream), :<, order.index(handler)
    end
  end

  {
    Accounts::PlayerDeleted => Game::Handlers::PlayerDeleted,
    Accounts::PlayerBanned => Game::Handlers::PlayerBanned,
    Accounts::VisibilityChanged => Game::Handlers::VisibilityChanged
  }.each do |event, handler|
    test "the removal subscribers run after #{handler.name} on #{event.name}" do
      order = subscribers(event)

      [ Game::Handlers::RemovalFollowUps, RemovalNotices ].each do |subscriber|
        assert_equal 1, order.count(subscriber)
        assert_operator order.index(subscriber), :>, order.index(handler)
      end
    end
  end

  {
    Accounts::PlayerDeleted => [ Game::Handlers::PlayerDeleted, Game::Market::Handlers::ReleasePlayerMarket ],
    Accounts::SteamLibrarySyncChanged => [ Game::Handlers::SteamLibrarySyncChanged, Game::Market::Handlers::EraseLibraryWanted ],
    Accounts::PlayerBanned => [ Game::Handlers::RemovalFollowUps, Game::Market::Handlers::RefreshWantedAfterRemoval ],
    Accounts::VisibilityChanged => [ Game::Handlers::RemovalFollowUps, Game::Market::Handlers::RefreshWantedAfterRemoval ]
  }.each do |event, (core, market)|
    test "#{market.name} runs after #{core.name} on #{event.name}" do
      order = subscribers(event)

      assert_equal 1, order.count(market)
      assert_operator order.index(market), :>, order.index(core)
    end
  end

  test "the market's wanted refresh after a removal also hears a deletion after the release" do
    order = subscribers(Accounts::PlayerDeleted)

    assert_operator order.index(Game::Market::Handlers::RefreshWantedAfterRemoval), :>, order.index(Game::Handlers::RemovalFollowUps)
  end

  test "PlayerStream is subscribed once to each event" do
    (PlayerStream::CUT_OFF_EVENTS + PlayerStream::PRIVACY_EVENTS + PlayerStream::EVENTS).each do |event|
      assert_equal 1, subscribers(event).count(PlayerStream), event.name
    end
  end
end
