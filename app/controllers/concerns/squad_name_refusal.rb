module SquadNameRefusal
  extend ActiveSupport::Concern

  private
    def squad_name_refusal(code, name)
      messages = { taken: t("squads.name.taken"), too_short: t("squads.name.too_short"), too_long: t("squads.name.too_long"), invalid: t("squads.name.invalid") }
      messages[squad_name_refusal_reason(code, name)]
    end

    def squad_name_refusal_reason(code, name)
      case code
      when :squad_name_taken then :taken
      when :invalid_squad_name then Game::Squads::NameRules.refusal(name) || :invalid
      end
    end
end
