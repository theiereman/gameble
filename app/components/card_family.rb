# The family icon a card wears: its own in the season's duels, otherwise the one its main theme belongs to, or none.
module CardFamily
  THEMES = {
    fps: %w[fps third_person_shooter war],
    rpg: %w[rpg souls_like adventure medieval open_world hack_and_slash],
    strategy: %w[strategy tower_defense deckbuilder puzzle],
    survival: %w[survival horror zombies post_apocalyptic stealth],
    management: %w[city_builder farming cosy simulation sandbox idle],
    arcade: %w[platformer racing sports fighting rhythm shoot_em_up roguelike metroidvania]
  }.freeze

  BY_THEME = THEMES.flat_map { |family, themes| themes.map { |theme| [ theme, family ] } }.to_h.freeze

  def self.for(card) = Game::ArenaPool.family(card.source_key) || BY_THEME[card.genre]
end
