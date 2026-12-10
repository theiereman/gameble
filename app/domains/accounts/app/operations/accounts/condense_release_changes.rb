module Accounts
  class CondenseReleaseChanges < ApplicationOperation
    def call(changes:)
      condensed = ClaudeWriter.condense(changes)
      step(condensed ? Success(condensed) : Failure(:writing_unavailable))
    end
  end
end
