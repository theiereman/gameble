require "test_helper"
require "support/market_core_handlers"
require "support/singleton_stub"
require "support/captured_metrics"

class Game::Handlers::MetricsTest < ActiveSupport::TestCase
  include MarketCoreHandlers
  include SingletonStub
  include CapturedMetrics

  test "a slot purchase counts with its kind and nothing else" do
    counted = capture_metrics { publish(Game::SlotBought.with(player_id: 1, kind: "deck", price: 0, settings_id: 0)) }

    assert_equal [ [ :count, "slot.bought", { kind: "deck" } ] ], counted
  end

  test "every counted event is heard once the transaction commits" do
    counted = capture_metrics do
      ActiveRecord::Base.transaction do
        publish(Game::PackOpened.new(data: { pack_id: 0, player_id: 0 }))
        assert_empty @seen
      end
    end

    assert_equal [ [ :count, "pack.opened", nil ] ], counted
  end

  test "a failing metric is reported and never breaks the event" do
    reported = []
    original = Rails.error.method(:report)
    Rails.error.define_singleton_method(:report) { |error, **| reported << error.message }
    stub_singleton(Sentry::Metrics, :count, ->(*, **) { raise "sentry down" }) { publish(Game::DuelFinished.new) }

    assert_equal [ "sentry down" ], reported
  ensure
    Rails.error.define_singleton_method(:report, original)
  end
end
