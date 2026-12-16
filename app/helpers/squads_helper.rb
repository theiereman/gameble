module SquadsHelper
  def squad_name(squad) = Game::Squads::DisplayName.call(squad)

  def squad_wins(squad) = t("squads.wins", count: Game::Squads::WarWins.of(squad))

  def squad_name_limit = Game::Squads::NameRules::LENGTH.max

  def squad_name_minimum = Game::Squads::NameRules::LENGTH.min

  def squad_dialog_id(kind, token = nil) = [ "squad", kind, token ].compact.join("-")
end
