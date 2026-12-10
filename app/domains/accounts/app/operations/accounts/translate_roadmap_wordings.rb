module Accounts
  class TranslateRoadmapWordings < ApplicationOperation
    def call(wordings:, length:)
      translations = ClaudeWriter.translate_wordings(wordings, length:)
      step(translations ? Success(translations) : Failure(:writing_unavailable))
    end
  end
end
