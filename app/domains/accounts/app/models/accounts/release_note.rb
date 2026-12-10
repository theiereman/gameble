module Accounts
  class ReleaseNote < ApplicationRecord
    self.table_name = "accounts_release_notes"

    TITLE_LENGTH = ReleaseNoteContent::TITLE_LENGTH
    BODY_LENGTH = ReleaseNoteContent::BODY_LENGTH
    TEXTS = ReleaseNoteContent::TEXTS
    PUBLISHED_STATES = %w[ready quiet].freeze
    CHOSEN_STATES = ReleaseNoteContent::CHOSEN_STATES

    has_secure_token :token, length: 24

    has_many :reads, class_name: "Accounts::ReleaseNoteRead", inverse_of: :release_note, dependent: nil

    enum :state, { preparing: "preparing", draft: "draft", ready: "ready", quiet: "quiet", skipped: "skipped" }, validate: true

    def self.stream_name
      "Accounts::ReleaseNotes"
    end

    def self.clean(texts) = ReleaseNoteContent.clean(texts)

    def self.clean_body(body) = ReleaseNoteContent.clean_body(body)

    def self.fitting?(texts)
      texts[:title_fr].length <= TITLE_LENGTH && texts[:title_en].length <= TITLE_LENGTH &&
        texts[:body_fr].length <= BODY_LENGTH && texts[:body_en].length <= BODY_LENGTH
    end

    def self.complete?(texts)
      TEXTS.all? { texts[it].present? }
    end

    def to_param
      token
    end

    def release_version
      ReleaseVersion.parse(version)
    end

    def texts
      TEXTS.index_with { self[it] }
    end

    def complete?
      self.class.complete?(texts)
    end

    def title(locale = I18n.locale)
      locale.to_s == "fr" ? title_fr : title_en
    end

    def body(locale = I18n.locale)
      locale.to_s == "fr" ? body_fr : body_en
    end
  end
end
