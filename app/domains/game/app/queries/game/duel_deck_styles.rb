module Game
  module DuelDeckStyles
    Matchup = Data.define(:wins, :duels)
    Row = Data.define(:style, :against, :overall)
    Table = Data.define(:axis, :rows)

    # Upper bound of each band's mean DEF a card, in tenths; the last band takes the rest.
    DEFENCE_BANDS = { strikers: 18, leaning_strikers: 26, balanced: 34, leaning_walls: 42, walls: nil }.freeze

    def self.call(lines, rules_version)
      sizes = DuelRules.for(rules_version)::DECK_SIZES
      [
        table(:defence, DEFENCE_BANDS.keys, lines) { |shape| defence_band(shape) },
        table(:size, sizes.to_a, lines, &:size)
      ]
    end

    def self.defence_band(shape)
      DEFENCE_BANDS.find { |_, tenths| tenths.nil? || shape.defence * 10 < tenths * shape.size }.first
    end

    def self.table(axis, styles, lines)
      outcomes = lines.flat_map do |line|
        challenger, opponent = yield(line.challenger), yield(line.opponent)
        next [] if challenger == opponent

        [ [ challenger, opponent, line.result == "challenger" ], [ opponent, challenger, line.result == "opponent" ] ]
      end
      by_style = outcomes.group_by(&:first)
      rows = styles.map do |style|
        mine = by_style.fetch(style, [])
        against = styles.index_with { |other| matchup(mine.select { it[1] == other }) }
        Row.new(style:, against:, overall: matchup(mine))
      end
      Table.new(axis:, rows:)
    end

    def self.matchup(outcomes) = Matchup.new(wins: outcomes.count(&:last), duels: outcomes.size)
    private_class_method :defence_band, :table, :matchup
  end
end
