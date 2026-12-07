module Accounts
  class UpdateSettings < ApplicationOperation
    UNSET = Object.new.freeze
    private_constant :UNSET

    def call(player:, reduced_motion: UNSET, rarity_aura: UNSET, menu_theme: UNSET)
      player = step require_player(player)
      attributes = step check(reduced_motion:, rarity_aura:, menu_theme:)

      transaction do
        player.update!(attributes)
        player
      end
    end

    private

    def require_player(player)
      player.is_a?(Player) && player.persisted? && !player.banned? ? Success(player) : Failure(:player_required)
    end

    def check(reduced_motion:, rarity_aura:, menu_theme:)
      attributes = { reduced_motion:, rarity_aura:, menu_theme: }.reject { |_, value| UNSET.equal?(value) }

      valid = [ true, false, nil ].include?(attributes.fetch(:reduced_motion, nil)) && [ true, false ].include?(attributes.fetch(:rarity_aura, true)) &&
        [ NilClass, String ].include?(attributes.fetch(:menu_theme, nil).class)
      valid ? Success(attributes) : Failure(:invalid_setting)
    end
  end
end
