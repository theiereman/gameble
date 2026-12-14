module Game
  module Services
    KEYS = %w[archives bourse exchanges exploration strategy].freeze

    Grade = Data.define(:grade, :percentile, :days_of_service)

    GRADES = [
      Grade.new(2, 0.50r, 14),
      Grade.new(3, 0.75r, 30),
      Grade.new(4, 0.90r, 90),
      Grade.new(5, 0.97r, 180)
    ].freeze

    SEATED_GRADE = 3
    MINIMUM_COHORT = 20

    FEATS = {
      "archives" => "boosters_5000",
      "bourse" => "insider_trading",
      "exchanges" => "friends_25",
      "exploration" => "prospecting_targets_exceeded",
      "strategy" => "de_facto_monopoly"
    }.freeze

    def self.thresholds(figures_by_service)
      figures_by_service.to_h do |service, figures|
        sorted = figures.sort
        [ service, GRADES.to_h { [ it.grade, [ percentile(sorted, it.percentile), 1 ].max ] } ]
      end
    end

    def self.percentiles(figures)
      sorted = figures.sort
      figures.map { |figure| 100 * sorted.bsearch_index { it >= figure } / figures.size }
    end

    def self.earned_grades(measure, thresholds)
      KEYS.each_with_object({}) do |service, earned|
        reached = GRADES.select { |grade| reaches?(measure, service, grade, thresholds) }.map(&:grade).max
        earned[service] = reached if reached
      end
    end

    def self.standings(measures)
      KEYS.each_with_object(Hash.new { |table, player_id| table[player_id] = {} }) do |service, table|
        figures = measures.map { it.figures.fetch(service) }
        measures.zip(percentiles(figures)).each { |measure, percentile| table[measure.player_id][service] = percentile }
      end
    end

    def self.worn(grades, current, percentiles = {})
      best = grades.values.max
      return current if best.nil? || grades[current] == best

      KEYS.select { grades[it] == best }.max_by { percentiles.fetch(it, -1) }
    end

    def self.percentile(sorted, fraction)
      sorted.empty? ? 0 : sorted[(fraction * sorted.size).ceil - 1]
    end

    def self.reaches?(measure, service, grade, thresholds)
      measure.figures.fetch(service) >= thresholds.fetch(service).fetch(grade.grade) && measure.days_of_service >= grade.days_of_service &&
        (grade != GRADES.last || measure.feats.include?(service))
    end
    private_class_method :percentile, :reaches?
  end
end
