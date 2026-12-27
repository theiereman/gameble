module Game
  module DrawOdds
    TOTAL = 10_000

    REGULAR = { 1 => 7_600, 2 => 1_900, 3 => 430, 4 => 65, 5 => 5 }.freeze

    GUARANTEE = { 3 => 8_600, 4 => 1_300, 5 => 100 }.freeze

    BONUS = { 2 => 7_000, 3 => 2_400, 4 => 500, 5 => 100 }.freeze

    DUEL = BONUS

    PIXEL_TOP = { 2 => 6_500, 3 => 2_500, 4 => 700, 5 => 300 }.freeze

    REWARD = { 2 => 7_000, 3 => 2_400, 4 => 588, 5 => 12 }.freeze

    WAR = REWARD

    DAILY_MISSION = { 2 => 8_000, 3 => 1_800, 4 => 190, 5 => 10 }.freeze

    WEEKLY_MISSION = WAR

    EPIC_OR_BETTER = { 4 => 9_809, 5 => 191 }.freeze
  end
end
