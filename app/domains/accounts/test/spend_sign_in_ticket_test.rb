require "test_helper"

class Accounts::SpendSignInTicketTest < ActiveSupport::TestCase
  def spend(nonce, expires_at: 2.minutes.from_now) = Accounts::SpendSignInTicket.new.call(nonce:, expires_at:)

  test "a ticket is spent only once" do
    assert spend("nonce-1").success?

    assert_equal :sign_in_ticket_spent, spend("nonce-1").failure
    assert spend("nonce-2").success?
  end

  test "an empty nonce is refused" do
    assert_equal :invalid_sign_in_ticket, spend("").failure
    assert_equal :invalid_sign_in_ticket, spend(nil).failure
  end

  test "spent tickets that have expired are cleared by the next one" do
    spend("nonce-1")
    travel 3.minutes

    spend("nonce-2")

    assert_equal [ "nonce-2" ], Accounts::SpentSignInTicket.pluck(:nonce)
  end
end
