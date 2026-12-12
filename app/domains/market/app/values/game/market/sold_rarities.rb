module Game
  module Market
    module SoldRarities
      RARITIES = %i[rare epic legendary].freeze
      NAMES = RARITIES.map(&:to_s).freeze

      def self.rarity?(rarity) = NAMES.include?(rarity.to_s)

      def self.tiers = Catalog::Rarity::TIERS.select { |_, rarity| RARITIES.include?(rarity) }.keys

      # The rarities the market sells each card at, by card id; a card published at none of them is left out.
      def self.of_cards(card_ids)
        Catalog::PublishedCardRarities.call(card_ids).transform_values { RARITIES & it }.reject { |_, sold| sold.empty? }
      end
    end
  end
end
