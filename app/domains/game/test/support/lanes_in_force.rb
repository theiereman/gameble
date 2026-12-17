module LanesInForce
  def self.included(base) = enforce_in(base)

  def self.enforce_in(base)
    return base.singleton_class.prepend(HandedOn) unless base.respond_to?(:setup)

    base.setup do
      @rules_in_force ||= Game::DuelRules.method(:current)
      Game::DuelRules.define_singleton_method(:current) { Game::DuelRules.of_kind(:lanes)::VERSION }
    end
    base.teardown do
      if @rules_in_force
        Game::DuelRules.define_singleton_method(:current, @rules_in_force)
        @rules_in_force = nil
      end
    end
  end

  module HandedOn
    def included(base = nil, &)
      super
      LanesInForce.enforce_in(base) if base
    end
  end
end
