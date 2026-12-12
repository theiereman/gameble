module Market
  class WantedChoicePolicy < ApplicationPolicy
    def new? = player?

    def create? = player?

    def preview? = player?
  end
end
