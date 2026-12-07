module Game
  module MenuThemeShelf
    Row = Data.define(:key, :state, :progress) do
      def active? = state == :active
      def locked? = state == :locked
      def default? = key == MenuThemes::DEFAULT
      def back = default? ? nil : CardBacks.find(MenuThemeShelf.back_key(key))
    end

    def self.call(player)
      held = MenuThemes.held(player)
      active = MenuThemes.active(player) || MenuThemes::DEFAULT
      states = [ MenuThemes::DEFAULT, *MenuThemes::KEYS ].index_with { state(it, active:, held:) }
      progress = SetBackProgress.call(player, states.select { |_, state| state == :locked }.keys.map { back_key(it) })

      states.map { |key, state| Row.new(key:, state:, progress: progress[back_key(key)]) }
    end

    def self.back_key(theme) = CardBacks.set_key(MenuThemes::SET_KIND, theme)

    def self.state(key, active:, held:)
      if key == active then :active
      elsif key == MenuThemes::DEFAULT || held.include?(key) then :unlocked
      else :locked
      end
    end

    private_class_method :state
  end
end
