module Catalog
  # The themes and tag classification a fresh database starts with; once a theme exists the administrators own the list.
  class InstallDefaultThemes < ApplicationOperation
    include ThemeEditing

    def call(themes:, dismissed_tags:)
      transaction do
        next [] if Theme.exists?

        installed = themes.map { |key, default| step install(key, default) }
        step classify(step(validate_tag_keys(dismissed_tags)), nil)
        ThemeNames.reload
        step publish_change(DefaultThemesInstalled.new(data: { theme_ids: installed.map(&:id) }))
        installed
      end
    end

    private

    def install(key, default)
      names = step validate_names(name_en: default["en"], name_fr: default["fr"])
      tag_keys = step validate_tag_keys(default["tags"])
      theme = Theme.create!(key:, **names)
      step classify(tag_keys, theme)
      Success(theme)
    end
  end
end
