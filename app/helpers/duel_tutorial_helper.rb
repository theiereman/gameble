# The steps of the lanes duel tutorial: each has a video recorded by script/duel_tutorial and the rule figures its
# caption states.
module DuelTutorialHelper
  DuelTutorialStep = Data.define(:scene, :title, :caption)

  SCENES = %w[stats deck place reveal wear win].freeze

  def duel_tutorial_steps
    figures = duel_tutorial_figures
    SCENES.map do |scene|
      DuelTutorialStep.new(scene:, title: t("duels.tutorial.steps.#{scene}.title"),
        caption: t("duels.tutorial.steps.#{scene}.caption", **figures))
    end
  end

  def duel_tutorial_media(scene, extension) = vite_asset_path("images/tutorial/#{scene}-#{I18n.locale}.#{extension}")

  private
    def duel_tutorial_figures
      rules = Game::LanesRules
      { min: rules.deck_sizes.min, max: rules.deck_sizes.max, deck_budget: rules.deck_budget, turns: rules.turns }
    end
end
