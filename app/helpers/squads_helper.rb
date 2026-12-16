module SquadsHelper
  def squad_name(squad) = Game::Squads::DisplayName.for(squad, current_player)

  def squad_wins(squad) = t("squads.wins", count: Game::Squads::WarWins.of(squad))

  def squad_war_end(war)
    day = war.ends_at.to_date
    l(day, format: day.day == 1 ? :long_day_first : :long_day)
  end

  def squad_name_limit = Game::Squads::NameRules::LENGTH.max

  def squad_name_minimum = Game::Squads::NameRules::LENGTH.min

  def squad_dialog_id(kind, token = nil) = [ "squad", kind, token ].compact.join("-")

  def crested_name(name_tag, crest, size: 16)
    tag.span(safe_join([ render(CrestComponent.new(squad: crest, size:)), name_tag ]), class: "player-name-crested")
  end

  def squad_crest_of(player) = Game::Squads::CrestsOf.for([ player ], viewer: current_player)[player.id]
end
