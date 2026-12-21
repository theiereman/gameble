module BackOffice
  class MarketSignalsPolicy < ApplicationPolicy
    def show? = moderator?
    def reopen? = Accounts::ActingStaff.call(player)
  end
end
