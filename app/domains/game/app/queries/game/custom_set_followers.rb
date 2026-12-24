module Game
  module CustomSetFollowers
    def self.count(token) = CustomSetFollow.joins(:custom_set).where(game_custom_sets: { token: }).count

    def self.by_token(tokens)
      return {} if tokens.empty?

      CustomSetFollow.joins(:custom_set).where(game_custom_sets: { token: tokens }).group("game_custom_sets.token").count
    end
  end
end
