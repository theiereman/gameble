module Game
  module Squads
    module NameKey
      HIDDEN_CHARACTERS = /[\p{Cc}\p{Cf}]/
      PLACEHOLDER_KEY = /\A(celluleoperationnelle|operationalcell)n?\d*\z/

      def self.of(name)
        name.to_s.unicode_normalize(:nfkc).downcase.unicode_normalize(:nfd).gsub(/\p{Mn}/, "").gsub(/[^\p{Alnum}]/, "")
      end

      def self.valid?(name)
        return false unless name.is_a?(String) && NAME_LENGTH.cover?(name.length) && !name.match?(HIDDEN_CHARACTERS)

        key = of(name)
        key.present? && !key.match?(PLACEHOLDER_KEY)
      end
    end
  end
end
