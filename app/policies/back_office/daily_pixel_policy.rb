module BackOffice
  class DailyPixelPolicy < ApplicationPolicy
    def show? = moderator?
  end
end
