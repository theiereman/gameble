module BackOffice
  class MissionsPolicy < ApplicationPolicy
    def show? = moderator?
  end
end
