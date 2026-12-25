module Game
  module Missions
    Mission = Data.define(:key, :target, :event, :player_keys, :source, :rows, :time) do
      def follows?(published) = published.is_a?(event)

      def count(player_id, window) = [ rows.call(player_id).where(time => window).count, target ].min

      def moments(published)
        published.data.values_at(*player_keys).compact.uniq.filter_map do |player_id|
          at = rows.call(player_id).where(source.call(published.data)).pick(time)
          [ player_id, at ] if at
        end
      end
    end
  end
end
