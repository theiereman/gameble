module Accounts
  class SpendSignInTicket < ApplicationOperation
    def call(nonce:, expires_at:)
      nonce = step require_nonce(nonce)

      transaction do
        SpentSignInTicket.where(expires_at: ..Time.current).delete_all
        step spend(nonce, expires_at)
      end
    end

    private

    def require_nonce(nonce)
      nonce.is_a?(String) && nonce.present? ? Success(nonce) : Failure(:invalid_sign_in_ticket)
    end

    # The unique index decides between two requests spending the same ticket at once.
    def spend(nonce, expires_at)
      spent = SpentSignInTicket.insert_all([ { nonce:, expires_at: } ], unique_by: :nonce)
      spent.rows.any? ? Success(nonce) : Failure(:sign_in_ticket_spent)
    end
  end
end
