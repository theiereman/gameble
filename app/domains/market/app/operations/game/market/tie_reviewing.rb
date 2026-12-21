module Game
  module Market
    module TieReviewing
      STREAM = "Game::Market$ties"

      private

      def require_staff(player) = Accounts::ActingStaff.call(player) ? Success(player) : Failure(:staff_required)

      def pair_of(account_token, other_token)
        accounts = [ account_token, other_token ].map { Accounts::PlayerByToken.call(it) }
        accounts.all? ? Success(accounts.map(&:id).sort) : Failure(:tie_not_found)
      end
    end
  end
end
