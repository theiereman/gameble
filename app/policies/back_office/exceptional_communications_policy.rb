module BackOffice
  class ExceptionalCommunicationsPolicy < ApplicationPolicy
    def index? = administrator?
    def create? = administrator?
    def update? = administrator?
    def publish? = administrator?
    def withdraw? = administrator?
    def dismiss? = administrator?
    def fallback? = administrator?
  end
end
