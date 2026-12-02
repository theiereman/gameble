module Game
  module OwnMetrics
    Metrics = Data.define(:service, :grade, :seat_held, :next_grade, :conditions, :mutation, :race, :evolution) do
      def highest? = next_grade.nil?

      def conditions_met = conditions.count(&:met?)
    end

    def self.for(player, now: Time.current)
      star = ServiceStar.for(player, player)
      return unless star&.measured?

      focus = focus_row(star)
      grade = focus.grade || 1
      next_grade = grade + 1 if grade < Services::GRADES.last.grade
      Metrics.new(service: focus.service, grade:, seat_held: !focus.seat_season.nil?, next_grade:,
        conditions: next_grade ? Conditions.for(player, focus, next_grade, now:) : [],
        mutation: (Mutation.nearest(star.rows, focus, next_grade) if next_grade && focus.grade),
        race: Race.for(player, focus, now:),
        evolution: Evolution.for(player, now:))
    end

    def self.focus_row(star)
      star.rows.find { it.service == star.worn_service } || star.rows.each_with_index.max_by { |row, index| [ row.percentile, -index ] }.first
    end
    private_class_method :focus_row
  end
end
