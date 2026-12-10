require_relative "../../app/domains/game/test/support/achievement_records"
require_relative "../../app/domains/game/test/support/set_tiers"

# Gives a player an earned profile title and, optionally, makes it their
# active one: the Adept rank of the fixture Valve studio set.
module ActiveTitles
  include SetTiers

  ACTIVE_TITLE_TEXT = "Adept · Valve".freeze

  def earn_title(player, equip: true)
    set_id = valve_set_id
    record_set_tier!(player, set_id, "silver")
    Game::ChooseProfileTitle.new.call(player:, rank: "adept", kind: "studio", key: "valve").value! if equip
  end

  def valve_set_id = catalog_sets(:valve_one).id
end
