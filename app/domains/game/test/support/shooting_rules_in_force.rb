# Puts the shooting duel's rules, version 2, in force for the duels a test starts.
module ShootingRulesInForce
  VERSION = 2

  def under_shooting_rules
    force_shooting_rules
    yield
  ensure
    release_shooting_rules
  end

  def force_shooting_rules
    singleton = Game::DuelRules.singleton_class
    singleton.alias_method :unforced_current, :current
    singleton.define_method(:current) { VERSION }
  end

  def release_shooting_rules
    singleton = Game::DuelRules.singleton_class
    singleton.alias_method :current, :unforced_current
    singleton.remove_method :unforced_current
  end
end
