module Accounts
  module WritingHelp
    def self.available? = ClaudeWriter.available?

    def self.translate(title:, body:) = ClaudeWriter.translate(title:, body:)

    def self.translate_wordings(wordings, length:) = ClaudeWriter.translate_wordings(wordings, length:)

    def self.condense(changes) = ClaudeWriter.condense(changes)
  end
end
