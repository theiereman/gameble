class AddSaleSlotPricesToGameMarketSettings < ActiveRecord::Migration[8.1]
  SLOT_PRICES = { 6 => 500, 7 => 1_000, 8 => 2_000, 9 => 3_000, 10 => 5_000 }.freeze

  def change
    SLOT_PRICES.each { |slot, price| add_column :game_market_settings, :"slot_price_sale_#{slot}", :bigint, null: false, default: price }
  end
end
