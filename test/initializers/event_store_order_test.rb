require "test_helper"
require_relative "../support/market_core_handlers"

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

  include MarketCoreHandlers

  {
    release: Game::Handlers::PlayerDeleted,
    library: Game::Handlers::SteamLibrarySyncChanged,
    season: Game::Handlers::SeasonPublished,
    removal: Game::Handlers::RemovalFollowUps
  }.each do |section, core|
    test "the market's #{section} step runs after #{core.name} on each event they share" do
      market = market_core_handler(section)

      market_core_events(section).each do |event|
        order = subscribers(event)

        assert_equal 1, order.count(market), event.name
        assert_operator order.index(market), :>, order.index(core), event.name
      end
    end
  end

  test "PlayerStream is subscribed once to each event" do
    (PlayerStream::CUT_OFF_EVENTS + PlayerStream::PRIVACY_EVENTS + PlayerStream::EVENTS).each do |event|
      assert_equal 1, subscribers(event).count(PlayerStream), event.name
    end
  end
end
