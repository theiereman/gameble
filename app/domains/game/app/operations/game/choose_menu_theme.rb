module Game
  class ChooseMenuTheme < Operation
    def call(player:, theme: nil)
      player = step require_player(player)
      theme = step known(theme)

      transaction do
        step lock_bank(player)
        step held(player, theme)
        step Accounts::UpdateSettings.new.call(player:, menu_theme: theme)
        step publish(MenuThemeChosen.new(data: { player_id: player.id, theme: }), stream_name: stream_name(player.id))
        theme
      end
    end

    private

    def known(key)
      return Success(nil) if key.blank?

      MenuThemes::KEYS.include?(key.to_s) ? Success(key.to_s) : Failure(:unknown_theme)
    end

    def held(player, theme)
      theme.nil? || MenuThemes.held(player).include?(theme) ? Success() : Failure(:theme_locked)
    end
  end
end
