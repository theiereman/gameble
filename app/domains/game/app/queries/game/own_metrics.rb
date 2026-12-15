module Game
  module OwnMetrics
    Metrics = Data.define(:service, :grade, :seat_held, :season_figure, :next_grade, :conditions, :race, :dormant) do
      def highest? = next_grade.nil?

      def rank = race.rank

      def conditions_met = conditions.count(&:met?)
    end

    def self.for(player, now: Time.current)
      star = ServiceStar.for(player, player)
      return unless star&.measured?

      focus = focus_row(star)
      grade = focus.grade || 1
      next_grade = grade + 1 if grade < Services::GRADES.last.grade
      Metrics.new(service: focus.service, grade:, seat_held: !focus.seat_season.nil?, season_figure: Post.season_figure(player, focus.service, now:), next_grade:,
        conditions: next_grade ? Conditions.for(player, focus, next_grade, now:) : [],
        race: Race.for(player, focus, now:, dormant: star.suspended), dormant: star.suspended)
    end

    def self.focus_row(star)
      star.rows.find { it.service == star.post_service } || star.rows.each_with_index.max_by { |row, index| [ row.percentile, -index ] }.first
    end
    private_class_method :focus_row
  end
end
