module Game
  module Market
    class ReviewTie < Operation
      include TieReviewing

      def call(player:, account_token:, other_token:, decision:)
        step require_staff(player)
        step(Failure(:unknown_decision)) unless TieReview::DECISIONS.include?(decision.to_s)
        pair = step pair_of(account_token, other_token)

        transaction do
          step(Failure(:tie_not_found)) unless TiedAccount.where(low_account_id: pair.first, high_account_id: pair.last).exists?
          step record(player, pair, decision.to_s)
          step publish(TieReviewed.new(data: { low_account_id: pair.first, high_account_id: pair.last, decision: decision.to_s, player_id: player.id }),
            stream_name: STREAM)
          pair
        end
      end

      private

      def record(player, (low, high), decision)
        row = { low_account_id: low, high_account_id: high, decision:, reviewer_id: player.id, reviewed_at: Time.current }
        TieReview.insert_all([ row ], unique_by: %i[low_account_id high_account_id]).rows.empty? ? Failure(:tie_already_reviewed) : Success()
      end
    end
  end
end
