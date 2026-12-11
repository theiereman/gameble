# The steps of the lanes duel tutorial: each has a video recorded by script/duel_tutorial and the rule figures its
# captions state.
module DuelTutorialHelper
  DuelTutorialStep = Data.define(:scene, :title, :captions)

  CAPTIONS = {
    "stats" => %i[values defence cost],
    "deck" => %i[size budget once],
    "place" => %i[secret budget lane],
    "reveal" => %i[order score stay],
    "wear" => %i[block out share],
    "win" => %i[points empty]
  }.freeze

  def duel_tutorial_steps
    figures = duel_tutorial_figures
    CAPTIONS.map do |scene, captions|
      DuelTutorialStep.new(scene:, title: t("duels.tutorial.steps.#{scene}.title"),
        captions: captions.map { t("duels.tutorial.steps.#{scene}.#{it}", **figures) })
    end
  end

  def duel_tutorial_media(scene, extension) = vite_asset_path("images/tutorial/#{scene}-#{I18n.locale}.#{extension}")

  private
    def duel_tutorial_figures
      rules = Game::LanesRules
      { weight: rules.defence_weight, min: rules.deck_sizes.min, max: rules.deck_sizes.max, deck_budget: rules.deck_budget,
        hand: rules.hand_size, most: rules.most_cards_a_turn, places: rules.cards_a_lane, turns: rules.turns,
        empty: rules.empty_turns_to_lose(:live), budgets: rules.turn_budgets.join(", ") }
    end
end
