# What ATQ / DEF pairs does the catalogue hold, and what do the local players own? Read-only.
# Run: bin/rails runner <this file>   (writes catalogue_pairs.json next to this file)
#
# Two readings of the latest published season:
#   derived: the publishing code of today (Steam::PrestigeScore, Catalog::RarityThresholds, Catalog::DuelDeciles) applied to the
#            real Steam review count and rating of each game, as a season published now would hold them;
#   stored:  the rarity, ATQ and DEF the local rows hold.
require "json"

connection = ActiveRecord::Base.connection
connection.execute("SET default_transaction_read_only = on")

season = Catalog::PublishedSeason.call
Row = Struct.new(:id, :review_count, :rating)

rows = connection.select_rows(<<~SQL.squish)
  SELECT card_seasons.id, card_seasons.rarity, card_seasons.duel_attack, card_seasons.duel_defence, card_seasons.review_count,
         card_seasons.rating, apps.review_count, apps.review_percent_positive
  FROM catalog_card_seasons card_seasons
  JOIN catalog_cards cards ON cards.id = card_seasons.card_id
  LEFT JOIN steam_apps apps ON cards.source_key = 'steam:' || apps.appid
  WHERE card_seasons.season_id = #{season.id}
  ORDER BY card_seasons.id
SQL

real = rows.select { |row| row[6] && row[7] }
deciles = Catalog::DuelDeciles.call(real.map { |row| Row.new(row[0], row[6], row[7]) })
tiers = Catalog::RarityThresholds.tiers(real.map { |row| Steam::PrestigeScore.call(percent_positive: row[7], review_count: row[6]) })
derived = real.each_with_index.map { |row, index| [ *deciles.fetch(row[0]), tiers[index] ] }
stored = rows.select { |row| row[2] }.map { |row| [ row[2], row[3], row[1] ] }
stored_pair = rows.to_h { |row| [ row[0], [ row[2], row[3] ] ] }

holdings = connection.select_rows("SELECT player_id, card_season_id FROM game_holdings WHERE quantity > 0 AND card_season_id IN (#{rows.map(&:first).join(',')})")
collections = holdings.group_by(&:first).values.map do |held|
  pairs = held.map { |_, id| stored_pair.fetch(id) }.reject { |pair| pair.first.nil? }
  { cards: pairs.size, pairs: pairs.uniq.size }
end

same_count = rows.count { |row| row[4] == row[6] }
out = {
  season: season.number,
  cards: rows.size,
  stored_review_count_equals_steam: same_count,
  review_count_range: { stored: rows.filter_map { |row| row[4] }.minmax, steam: real.map { |row| row[6] }.minmax },
  derived:, stored:,
  local_collections: collections.sort_by { |c| c[:cards] }
}
File.write(File.join(__dir__, "catalogue_pairs.json"), JSON.generate(out))
puts "season #{season.number}: #{rows.size} cards, #{real.size} with real Steam reviews, #{same_count} whose stored review count is Steam's; #{collections.size} local collections"
