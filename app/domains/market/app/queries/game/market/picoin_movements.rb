module Game
  module Market
    # What each player sold, bought or minted: a read-only row per movement, whatever its direction.
    module PicoinMovements
      KINDS = %w[sale purchase mint].freeze

      def self.call
        ReadOnlyRelation.of(LedgerEntry.where(kind: KINDS).where("available_delta + committed_delta <> 0")
          .select(:player_id, Arel.sql("ABS(available_delta + committed_delta) AS amount"), Arel.sql("created_at AS counted_at")))
      end
    end
  end
end
