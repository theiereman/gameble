require "support/singleton_stub"

# PiCoins given to and read from players' wallets, and the ledger behind them.
module MarketWallets
  include SingletonStub

  def wallet(player) = Game::Market::Wallet.find_by!(player_id: player.id)
  def figures(player) = wallet(player).attributes.values_at("available", "committed")
  def set_available(player, amount) = Game::Market::Wallet.where(player_id: player.id).update_all(available: amount)

  # Minted PiCoins, `committed` of them already held.
  def give_picoins(player, available:, committed: 0, settings: Game::Market::CurrentSettings.call)
    post_entry(player, :mint, available_delta: available + committed, committed_delta: 0, settings:)
    post_entry(player, :hold, available_delta: -committed, committed_delta: committed, settings:)
  end

  def commission_on(price, settings) = Game::Market::AuctionMath.commission(price, settings.commission_basis_points)

  def minimum_bid_on(price:, starting_price:, settings:)
    Game::Market::AuctionMath.minimum_bid(price:, starting_price:, basis_points: settings.increment_basis_points)
  end

  def create_wallet!(player, **figures) = Game::Market::Wallet.create!(player_id: player.id, **figures)
  def available_total = Game::Market::Wallet.sum(:available)

  def slot_purchase_entries(player)
    Game::Market::LedgerEntry.where(player_id: player.id, kind: "slot_purchase").pluck(:available_delta, :settings_id)
  end

  def ledger_kinds(player) = Game::Market::LedgerEntry.where(player_id: player.id).distinct.order(:kind).pluck(:kind)

  def mint!(player, amount, settings: Game::Market::CurrentSettings.call)
    Game::Market::Ledger.post(Game::Market::Mint.credit(player_id: player.id, amount:, settings_id: settings.id))
  end

  # One ledger line as given, without touching the wallet, for what only reads the ledger.
  def ledger_line!(player, kind, available:, settings:, committed: 0, at: Time.current)
    Game::Market::LedgerEntry.create!(player_id: player.id, kind:, available_delta: available, committed_delta: committed, settings_id: settings.id, created_at: at)
  end

  def wallet_count = Game::Market::Wallet.count
  def with_ledger_deadlock(&) = stub_singleton(Game::Market::Ledger, :post, ->(_entries) { raise ActiveRecord::Deadlocked }, &)

  def ledger_entry_count = Game::Market::LedgerEntry.count

  def stamp_entry_count = Game::Market::LedgerEntry.where(kind: "stamp").count

  private

  def post_entry(player, kind, available_delta:, committed_delta:, settings:)
    Game::Market::Ledger.post([ Game::Market::Ledger::Entry.new(player_id: player.id, kind:, available_delta:, committed_delta:, settings_id: settings.id) ])
  end
end
