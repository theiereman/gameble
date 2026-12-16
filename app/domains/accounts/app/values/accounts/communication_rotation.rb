module Accounts
  class CommunicationRotation
    WINDOW = 6.hours.to_i

    def self.window_number(time)
      time.to_i / WINDOW
    end

    def initialize(keys)
      @keys = keys.sort
    end

    def key_at(time)
      return if @keys.empty?

      cycle, position = self.class.window_number(time).divmod(@keys.size)
      order(cycle)[position]
    end

    private
      def order(cycle)
        return @keys if @keys.size < 3

        shuffled = shuffle(cycle)
        shuffled[0], shuffled[1] = shuffled[1], shuffled[0] if cycle.positive? && shuffled.first == shuffle(cycle - 1).last
        shuffled
      end

      def shuffle(cycle)
        @keys.sort_by { Digest::SHA256.hexdigest("communication:#{cycle}:#{it}") }
      end
  end
end
