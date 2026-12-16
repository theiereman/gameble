module Game
  module Market
    # What each player paid the Brotherhood in listing stamps and sale commissions: a read-only entry per payment.
    module FeeMovements
      KINDS = %w[stamp commission].freeze

      def self.call = ReadOnlyRelation.of(LedgerEntry.where(kind: KINDS))
    end
  end
end
