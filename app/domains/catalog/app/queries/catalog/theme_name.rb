module Catalog
  class ThemeName < ActiveSupport::CurrentAttributes
    attribute :by_key

    def self.call(key)
      names = (self.by_key ||= Theme.pluck(:key, :name_en, :name_fr).to_h { |theme_key, en, fr| [ theme_key, { "en" => en, "fr" => fr } ] })
      names.dig(key.to_s, I18n.locale.to_s == "fr" ? "fr" : "en")
    end

    def self.reload
      self.by_key = nil
    end
  end
end
