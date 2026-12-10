module Accounts
  module ReleaseNoteContent
    TITLE_LENGTH = 80
    BODY_LENGTH = 1500
    TEXTS = %i[title_fr title_en body_fr body_en].freeze
    CHOSEN_STATES = %w[draft ready quiet skipped].freeze

    def self.clean(texts)
      {
        title_fr: texts[:title_fr].to_s.squish, title_en: texts[:title_en].to_s.squish,
        body_fr: clean_body(texts[:body_fr]), body_en: clean_body(texts[:body_en])
      }
    end

    def self.clean_body(body)
      body.to_s.gsub("\r\n", "\n").lines.map(&:rstrip).join("\n").gsub(/\n{3,}/, "\n\n").strip
    end
  end
end
