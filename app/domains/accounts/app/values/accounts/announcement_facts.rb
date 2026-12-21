module Accounts
  class AnnouncementFacts
    class Rejected < StandardError; end

    PLAYER_WORDS = %w[player members member user users login handle nickname username name email steam token tokens id ids uid uuid owner buyer seller winner author players steamid captain].freeze
    MAX_TEXT = 200
    MAX_DEPTH = 3

    def initialize(facts)
      raise Rejected, "facts must be a hash" unless facts.is_a?(Hash) && facts.any?

      @facts = check_hash(facts, 1)
    end

    def to_json(*)
      JSON.generate(@facts)
    end

    private
      def check_hash(hash, depth)
        raise Rejected, "facts nest too deeply" if depth > MAX_DEPTH

        hash.to_h { |key, value| [ check_key(key), check_value(value, depth) ] }
      end

      def check_array(array, depth)
        raise Rejected, "facts nest too deeply" if depth >= MAX_DEPTH

        array.map { check_value(it, depth + 1) }
      end

      def check_key(key)
        text = key.to_s
        raise Rejected, "fact key #{text.inspect} is not a plain name" unless text.match?(/\A[a-z][a-z0-9_]*\z/)
        raise Rejected, "fact key #{text.inspect} names player data" if text.split("_").intersect?(PLAYER_WORDS)

        text
      end

      def check_value(value, depth)
        case value
        when Hash then check_hash(value, depth + 1)
        when Array then check_array(value, depth)
        when String then check_text(value)
        when Integer, true, false, nil then value
        when Float then value.finite? ? value : raise(Rejected, "fact figure is not finite")
        else raise Rejected, "fact value of #{value.class} is not plain data"
        end
      end

      def check_text(text)
        raise Rejected, "fact text is not valid" unless text.valid_encoding?
        raise Rejected, "fact text is too long" if text.length > MAX_TEXT
        raise Rejected, "fact text looks like player data" if text.match?(/@|https?:|\b[0-9a-f]{8}-[0-9a-f]{4}-|\A[A-Za-z0-9-]{20,}\z|\b7656\d{13}\b/i)

        text.squish
      end
  end
end
