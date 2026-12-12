# The archives (their stock, deposits and withdrawals) and the cards players want.
module MarketArchive
  def stock!(card_season, quantity: 1) = Game::Market::ArchiveStock.create!(card_season_id: card_season.id, quantity:)
  def empty_archive_stock! = Game::Market::ArchiveStock.delete_all

  def deposit!(player, card_season, quantity:, updated_at: Time.current)
    Game::Market::ArchiveDeposit.create!(player_id: player.id, card_season_id: card_season.id, quantity:, updated_at:)
  end

  def deposited_copies(player, card_season) = Game::Market::ArchiveDeposit.find_by(player_id: player.id, card_season_id: card_season.id)&.quantity.to_i
  def deposited_total = Game::Market::ArchiveDeposit.sum(:quantity)

  def withdrawal!(player, card_season, **attributes)
    Game::Market::ArchiveWithdrawal.create!(player_id: player.id, card_season_id: card_season.id, purchase_token: SecureRandom.base58(24), **attributes)
  end

  def withdrawal_count = Game::Market::ArchiveWithdrawal.count
  def assert_purchase_token(value) = assert_match(Game::Market::ArchiveWithdrawal::PURCHASE_TOKEN_FORMAT, value)

  def want!(player, card_season, reason: "goal")
    Game::Market::Wanted.create!(player_id: player.id, card_id: card_season.card_id, reason:)
  end

  def wanted_by!(players, card_season, reason: "goal")
    Game::Market::Wanted.insert_all(players.map { { player_id: it.id, card_id: card_season.card_id, reason:, rarities: nil } })
  end

  def performing_wanted_refreshes(&) = perform_enqueued_jobs(only: Game::Market::RefreshWantedJob, &)
  def add_deposits!(player, quantities, at:) = Game::Market::ArchiveDeposit.add(player.id, quantities, at)
  def withdrawal_count_of(player) = Game::Market::ArchiveWithdrawal.where(player_id: player.id).count
  def wanted_count(player) = Game::Market::Wanted.where(player_id: player.id).count
  def wanted_refresh_player_ids = enqueued_jobs.select { it[:job] == Game::Market::RefreshWantedJob }.map { it[:args].first }
  def insert_wanted!(rows) = Game::Market::Wanted.insert_all(rows)
end
