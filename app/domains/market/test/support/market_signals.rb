# Signals of accounts that may belong to one person.
module MarketSignals
  def signal!(account, signal, other: nil, facts: {}, refreshed_at: Time.current)
    Game::Market::AltSignal.create!(account_id: account.id, signal:, other_account_id: other&.id, facts:, refreshed_at:)
  end

  def tie_accounts!(one, two, signal, facts: {}, refreshed_at: Time.current)
    low, high = [ one, two ].sort_by(&:id)
    Game::Market::TiedAccount.create!(low_account_id: low.id, high_account_id: high.id, signal:, facts:, refreshed_at:)
  end

  def forget_alt_signals! = Game::Market::AltSignal.delete_all
  def forget_tied_accounts! = Game::Market::TiedAccount.delete_all
  def alt_signal_row_count = Game::Market::AltSignal.count + Game::Market::TiedAccount.count

  def tied_account_count(player)
    Game::Market::TiedAccount.where(low_account_id: player.id).or(Game::Market::TiedAccount.where(high_account_id: player.id)).count
  end
end
