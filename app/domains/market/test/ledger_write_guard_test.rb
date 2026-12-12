require "test_helper"

class Game::Market::LedgerWriteGuardTest < ActiveSupport::TestCase
  ALLOWED = %w[
    app/domains/market/app/models/game/market/ledger.rb
    app/domains/market/app/models/game/market/wallet.rb
    app/domains/market/app/models/game/market/ledger_entry.rb
  ].freeze

  WRITE_METHODS = "create|insert|upsert|update|delete|destroy|new|find_or_create|find_or_initialize|increment|decrement|touch"
  MODEL_WRITES = /\b(?:Wallet|LedgerEntry)\b[^\n]*?\.\s*(?:#{WRITE_METHODS})\w*/
  RELATION_WRITES = /\b(?:wallets?|ledger_entries)\b\s*[^\n]*?(?:\.\s*(?:#{WRITE_METHODS}|build)\w*|<<)/
  RAW_WRITES = /(?:INSERT\s+INTO|UPDATE|DELETE\s+FROM)\s+game_market_(?:wallets|ledger_entries)/i

  test "no file but Ledger writes a wallet or an entry" do
    offenders = Dir[Rails.root.join("{app,lib}/**/*.{rb,rake,erb}")].filter_map do |path|
      relative = Pathname(path).relative_path_from(Rails.root).to_s
      next if ALLOWED.include?(relative) || relative.include?("/test/")

      source = File.read(path)
      relative if [ MODEL_WRITES, RELATION_WRITES, RAW_WRITES ].any? { source.match?(it) }
    end

    assert_empty offenders
  end

  test "the guard sees a write when there is one" do
    assert_match MODEL_WRITES, "Game::Market::Wallet.update_all(available: 1)"
    assert_match MODEL_WRITES, "LedgerEntry.insert_all!(rows)"
    assert_match RAW_WRITES, "UPDATE game_market_wallets SET available = 0"
  end

  test "the guard sees a write chained after a scope or a lock" do
    assert_match MODEL_WRITES, "Game::Market::Wallet.where(player_id:).update_all(available: 0)"
    assert_match MODEL_WRITES, "Wallet.lock.find_by(player_id:).update!(available: 0)"
    assert_match MODEL_WRITES, "LedgerEntry.where(kind: :sale).delete_all"
    assert_match RELATION_WRITES, "player.wallet.where(id: 1).update_all(available: 0)"
    assert_match RELATION_WRITES, "player.ledger_entries.where(kind: :sale).destroy_all"
  end

  test "the guard leaves a read alone" do
    assert_no_match MODEL_WRITES, "Wallet.where(player_id:).pluck(:available)"
    assert_no_match MODEL_WRITES, "LedgerEntry.where(kind: :sale).sum(:amount)"
    assert_no_match RELATION_WRITES, "player.wallet.available"
  end
end
