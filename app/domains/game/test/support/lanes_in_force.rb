# Puts the lanes rules back in force for a test of the lanes duel: duels it starts and challenges it sends follow them.
module LanesInForce
  def before_setup
    @rules_in_force = Game::DuelRules.method(:current)
    Game::DuelRules.define_singleton_method(:current) { Game::DuelRules.of_kind(:lanes)::VERSION }
    super
  end

  def after_teardown
    super
  ensure
    Game::DuelRules.define_singleton_method(:current, @rules_in_force)
  end
end
