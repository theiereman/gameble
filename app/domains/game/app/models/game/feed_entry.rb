module Game
  class FeedEntry < ApplicationRecord
    self.table_name = "game_feed_entries"

    NOTABLE_TIER = 4
    DISCOVERY_TIER = 3

    KINDS = %w[pull discovery trade repost set verdict sale duel_stats promotion reorganisation nomination].freeze

    RECORD_COMPLETION_SQL = <<~SQL.squish.freeze
      WITH reached AS (
        SELECT player_id, reached_by, reached_at, pack_id
          FROM game_set_tiers
         WHERE player_id = :player_id AND set_id = :set_id AND tier = 'complete'
      ),
      results AS (
        SELECT tiers.set_id, tiers.tier, tiers.reached_at
          FROM game_set_tiers AS tiers
          JOIN reached ON tiers.player_id = reached.player_id AND tiers.reached_by = reached.reached_by
           AND tiers.reached_at = reached.reached_at AND tiers.pack_id IS NOT DISTINCT FROM reached.pack_id
      ),
      highest AS (
        SELECT set_id, tier, reached_at FROM results ORDER BY tier = 'complete' DESC, set_id LIMIT 1
      )
      INSERT INTO game_feed_entries (kind, player_id, set_id, tier, set_count, notable, occurred_at, created_at, updated_at)
      SELECT 'set', :player_id, highest.set_id, highest.tier, (SELECT COUNT(*) FROM results), TRUE,
             highest.reached_at, :now, :now
        FROM highest
          ON CONFLICT (player_id, occurred_at) WHERE kind = 'set' DO UPDATE
         SET set_id = excluded.set_id, tier = excluded.tier, set_count = excluded.set_count, updated_at = excluded.updated_at
       WHERE (game_feed_entries.set_id, game_feed_entries.tier, game_feed_entries.set_count)
             IS DISTINCT FROM (excluded.set_id, excluded.tier, excluded.set_count)
    SQL

    scope :newest_first, -> { order(occurred_at: :desc, id: :desc) }

    def self.record_pack(pack, rarities, now, discovered: [])
      cards = pack.card_season_ids.each_with_index.filter_map { |id, position| [ id, position, rarities[id] ] if rarities[id] }
      firsts = discovered.filter_map { |id| cards.find { |card_id, _, tier| card_id == id && tier >= DISCOVERY_TIER }&.at(1) }
      chosen = cards.filter_map do |id, position, tier|
        if firsts.include?(position) then [ id, position, tier, "discovery" ]
        elsif tier >= NOTABLE_TIER then [ id, position, tier, "pull" ]
        end
      end
      notable = chosen.any?
      chosen = [ cards.max_by { |_, position, tier| [ tier, -position ] } ].compact.map { |card| [ *card, "pull" ] } unless notable
      return if chosen.empty?

      rows = chosen.map do |id, position, tier, kind|
        { kind:, player_id: pack.player_id, pack_id: pack.id, card_season_id: id, position:, rarity: tier,
          notable:, occurred_at: now, created_at: now, updated_at: now }
      end
      insert_all(rows, unique_by: %i[pack_id position], record_timestamps: false)
    end

    def self.record_repost(player_id:, card_season_id:, at:)
      rarity = Catalog::CardSeason.where(id: card_season_id).pick(:rarity)
      create!(kind: "repost", player_id:, card_season_id:, rarity: Catalog::Rarity::TIERS.key(rarity.to_sym),
        notable: true, occurred_at: at)
    end

    def self.record_trade(trade_id:, proposer_id:, recipient_id:, offer:, request:, rarities:, at:)
      card = best_card(offer, rarities)
      partner_card = best_card(request, rarities)
      return false unless card && partner_card

      row = { kind: "trade", player_id: proposer_id, partner_id: recipient_id, trade_id:, card_season_id: card,
        partner_card_season_id: partner_card, rarity: [ rarities[card], rarities[partner_card] ].max, notable: true,
        occurred_at: at, created_at: at, updated_at: at }
      insert_all([ row ], unique_by: :trade_id, record_timestamps: false).rows.any?
    end

    def self.record_completion(player_id:, set_id:, now:)
      binds = { player_id:, set_id:, now: }
      connection.exec_update(sanitize_sql_array([ RECORD_COMPLETION_SQL, binds ]), "Game::FeedEntry Record Completion")
    end

    def self.verdict_of?(week_start) = exists?(kind: "verdict", occurred_at: week_start.to_time(:utc))

    def self.record_verdict(player_id:, week_start:, now:)
      row = { kind: "verdict", player_id:, notable: true, occurred_at: week_start.to_time(:utc), created_at: now, updated_at: now }
      insert_all([ row ], unique_by: :index_game_feed_entries_one_verdict_per_week, record_timestamps: false)
    end

    def self.record_duel_stats(moves:, week_start:, now:)
      row = { kind: "duel_stats", moves:, notable: true, occurred_at: week_start.to_time(:utc), created_at: now, updated_at: now }
      insert_all([ row ], unique_by: :index_game_feed_entries_one_duel_stats_per_week, record_timestamps: false)
    end

    def self.record_promotion(player_id:, service:, grade:, now:)
      create!(kind: "promotion", player_id:, service:, grade:, notable: true, occurred_at: now, created_at: now, updated_at: now)
    end

    def self.reorganised? = exists?(kind: "reorganisation")

    def self.record_reorganisation(now:)
      row = { kind: "reorganisation", notable: true, occurred_at: now, created_at: now, updated_at: now }
      insert_all([ row ], unique_by: :index_game_feed_entries_one_reorganisation, record_timestamps: false)
    end

    def self.record_nomination(season_number:, now:)
      create!(kind: "nomination", season_number:, notable: true, occurred_at: now, created_at: now, updated_at: now)
    end

    def self.record_sale(buyer_id:, card_season_id:, price:, settings:, at:, listing_id: nil, order_id: nil)
      rarity = Catalog::Rarity::TIERS.key(Catalog::CardSeason.where(id: card_season_id).pick(:rarity)&.to_sym)
      return unless rarity && notable_sale?(rarity, price, settings)

      row = { kind: "sale", player_id: buyer_id, listing_id:, order_id:, card_season_id:, rarity:, notable: true,
        occurred_at: at, created_at: at, updated_at: at }
      unique_by = order_id ? :index_game_feed_entries_one_sale_per_order : :index_game_feed_entries_one_sale_per_listing
      insert_all([ row ], unique_by:, record_timestamps: false)
    end

    def self.notable_sale?(rarity, price, settings)
      rarity >= NOTABLE_TIER ||
        price >= settings.feed_threshold_multiple * settings.minimum_price(Catalog::Rarity::TIERS.fetch(rarity))
    end
    private_class_method :notable_sale?

    def self.best_card(card_season_ids, rarities)
      card_season_ids.select { rarities[it] }.min_by { |id| [ -rarities[id], id ] }
    end
    private_class_method :best_card
  end
end
