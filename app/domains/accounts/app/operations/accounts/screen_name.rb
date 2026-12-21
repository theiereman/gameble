module Accounts
  class ScreenName < ApplicationOperation
    def call(name:)
      verdict = NameScreener.screen(name)
      step(verdict ? Success(verdict) : Failure(:screening_unavailable))
    end
  end
end
