module Game
  # The season decks every player can duel with, whether or not they own the games in them.
  module Loadouts
    PREFIX = "loadout-".freeze

    Loadout = Data.define(:key, :appids) do
      def token = "#{PREFIX}#{key}"

      def games = ArenaPool.games(appids)
    end

    ALL = [
      Loadout.new(key: "assault", appids: [
        347800, 609110, 460950, 588650, 274170, 1533420, 504230,
        964800, 562860, 824600, 782330, 1172470, 594650, 581320, 359550
      ].freeze),
      Loadout.new(key: "conquest", appids: [
        628670, 900040, 283640, 362960, 1184370, 435150, 719040, 814380,
        248610, 307670, 718650, 590380, 281990, 466560, 1142710
      ].freeze),
      Loadout.new(key: "shelter", appids: [
        773790, 840010, 569480, 1062090, 457140, 1336490, 493340,
        252330, 360170, 738520, 846770, 1670870, 815370, 274520, 305620
      ].freeze)
    ].freeze

    def self.find(token) = ALL.find { it.token == token }

    def self.default = ALL.first

    def self.tokens = ALL.map(&:token)

    def self.other_than(loadout, random: Random.new) = (ALL - [ loadout ]).sample(random:)
  end
end
