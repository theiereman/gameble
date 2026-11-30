class RestoreBeatenOutcomeOfSettledBids < ActiveRecord::Migration[8.1]
  def up
    lost_listing_ids = select_values("SELECT DISTINCT listing_id FROM game_market_bids WHERE outcome = 'lost'")
    lost_listing_ids.each do |listing_id|
      covered_ids = covered_bid_ids(select_rows("SELECT id, outcome, maximum FROM game_market_bids WHERE listing_id = #{Integer(listing_id)} ORDER BY id"))
      safety_assured { execute "UPDATE game_market_bids SET outcome = 'beaten' WHERE id IN (#{covered_ids.join(',')})" } if covered_ids.any?
    end
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end

  private

  def covered_bid_ids(rows)
    leader_maximum = nil
    rows.each_with_object([]) do |(id, outcome, maximum), covered|
      case outcome
      when "voided" then leader_maximum = nil
      when "raise" then leader_maximum = maximum
      when "beaten" then next
      else
        if outcome == "lost" && leader_maximum && maximum <= leader_maximum
          covered << id
        else
          leader_maximum = maximum
        end
      end
    end
  end
end
