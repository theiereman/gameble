require_relative "../../../game/test/support/feed_entries"

# Settings versions for the tests that touch the market.
#
#   open_market!                       # a new version in force, open, at the starting values
#   open_market!(entrustment_rare: 60)
#   close_market!                      # a new version in force, closed
#   forget_market!                     # no version at all, as before the first one, with no PiCoins either
module MarketSettings
  include FeedEntries

  def open_market!(**overrides)
    Game::Market::Settings.create!(Game::Market::StartingSettings::ATTRIBUTES.merge(open: true, **overrides))
  end

  def close_market!(**overrides)
    open_market!(open: false, **overrides)
  end

  def forget_market!
    forget_sale_entries
    [ Game::Market::LedgerEntry, Game::Market::Order, Game::Market::Wallet, Game::Market::ArchiveWithdrawal, Game::Market::Settings ].each(&:delete_all)
  end

  def market_settings_count = Game::Market::Settings.count
  def delete_market_settings! = Game::Market::Settings.delete_all
  def mark_market_never_opened! = Game::Market::Settings.update_all(first_opened_at: nil)
  def starting_setting(name) = Game::Market::StartingSettings::ATTRIBUTES.fetch(name)
end
