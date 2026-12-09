module Game
  module Market
    # One version of every economy value. A version is never changed: a change inserts the next one, naming the version it replaces.
    class Settings < ApplicationRecord
      self.table_name = "game_market_settings"

      self.ignored_columns += %w[
        archive_cap_rare archive_cap_window_days_rare archive_cap_epic archive_cap_window_days_epic
        archive_cap_legendary archive_cap_window_days_legendary
      ]

      has_secure_token :token, length: 24

      def readonly? = persisted?

      NOT_CARRIED = %w[id token author_id replaces_id created_at].freeze

      # The unsaved next version: every value of this one, the given changes, and this one named as the version it replaces.
      def successor(author:, **changes)
        self.class.new(attributes.except(*NOT_CARRIED).merge(changes.stringify_keys).merge("author_id" => author.id, "replaces_id" => id))
      end

      def entrustment(rarity) = public_send(:"entrustment_#{rarity}")

      def stamp(rarity) = public_send(:"stamp_#{rarity}")

      def minimum_price(rarity) = public_send(:"minimum_price_#{rarity}")

      def archive_price(rarity) = public_send(:"archive_price_#{rarity}")

      def slot_price(kind, slot)
        raise ArgumentError, "no price for #{kind} slot #{slot}" unless SettingsRules::PRICED_SLOTS[kind]&.include?(slot)

        public_send(:"slot_price_#{kind}_#{slot}")
      end
    end
  end
end
