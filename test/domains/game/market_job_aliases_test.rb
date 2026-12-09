require "test_helper"

# Jobs enqueued before the market jobs moved under Game::Market still name their old class.
class Game::MarketJobAliasesTest < ActiveSupport::TestCase
  ALIASED = %w[CloseDueAuctions ArchiveStocks CheckMarketHealth ReconcileWallets RefreshAltSignals OpenArchiveAuctions].freeze

  test "each old job class is the new one under its former name, on the same queue" do
    ALIASED.each do |name|
      old = "Game::#{name}Job".constantize
      current = "Game::Market::#{name}Job".constantize

      assert_operator old, :<, current, name
      assert_equal current.new.queue_name, old.new.queue_name, name
    end
  end

  test "a job enqueued under the old name performs" do
    assert_nothing_raised { Game::ArchiveStocksJob.perform_now }
  end
end
