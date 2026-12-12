module Accounts
  class TranslateReleaseText < ApplicationOperation
    def call(title:, body:)
      translation = ClaudeWriter.translate(title:, body:)
      step(translation ? Success(translation) : Failure(:writing_unavailable))
    end
  end
end
