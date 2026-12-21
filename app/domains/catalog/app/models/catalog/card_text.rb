module Catalog
  class CardText < ApplicationRecord
    self.table_name = "catalog_card_texts"

    LOCALES = %w[en fr].freeze

    belongs_to :card, class_name: "Catalog::Card", inverse_of: :texts

    scope :facts, -> { select(:card_id, :locale, :title) }
    scope :in_locale, ->(locale) { where(locale: locale.to_s) }
    scope :naming, ->(key) { where("title_key LIKE ?", "%#{key}%") }

    validates :locale, inclusion: { in: LOCALES }
    validates :title, presence: true
  end
end
