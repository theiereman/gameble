# What one player's name is on in the market's tables, written and read straight.
module MarketAccountReads
  def create_wallet!(player, **figures) = Game::Market::Wallet.create!(player_id: player.id, **figures)

  def available_total = Game::Market::Wallet.sum(:available)

  def add_deposits!(player, quantities, at:) = Game::Market::ArchiveDeposit.add(player.id, quantities, at)

  def slot_purchase_entries(player)
    Game::Market::LedgerEntry.where(player_id: player.id, kind: "slot_purchase").pluck(:available_delta, :settings_id)
  end

  def ledger_kinds(player) = Game::Market::LedgerEntry.where(player_id: player.id).distinct.order(:kind).pluck(:kind)

  def noticed_player_ids = Game::Market::Notice.pluck(:player_id)

  def wanted_count(player) = Game::Market::Wanted.where(player_id: player.id).count

  def tied_account_count(player)
    Game::Market::TiedAccount.where(low_account_id: player.id).or(Game::Market::TiedAccount.where(high_account_id: player.id)).count
  end

  def order_player_ids(order) = Game::Market::Order.where(id: order.id).pluck(:player_id)

  def withdrawal_count_of(player) = Game::Market::ArchiveWithdrawal.where(player_id: player.id).count

  def wanted_refresh_player_ids = enqueued_jobs.select { it[:job] == Game::Market::RefreshWantedJob }.map { it[:args].first }
end
