module Game
  module Market
    class ReopenTie < Operation
      include TieReviewing

      def call(player:, account_token:, other_token:)
        step require_staff(player)
        pair = step pair_of(account_token, other_token)

        transaction do
          step(Failure(:tie_not_reviewed)) if TieReview.of_pair(pair).delete_all.zero?
          step publish(TieReopened.new(data: { low_account_id: pair.first, high_account_id: pair.last, player_id: player.id }), stream_name: STREAM)
          pair
        end
      end
    end
  end
end
