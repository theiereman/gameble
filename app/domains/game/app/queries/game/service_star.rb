module Game
  module ServiceStar
    Row = Data.define(:service, :grade, :figure, :percentile, :seat_season)

    Star = Data.define(:title, :worn_service, :post_service, :suspended, :rows) do
      def measured? = rows.all?(&:percentile)
    end

    def self.for(player, viewer)
      return unless ProfileAccess.visible?(viewer, player)

      held = WornTitle.held(player)
      title = held.title
      grades = ServiceGrade.where(player_id: player.id).pluck(:service, :grade).to_h
      standings = ServiceStanding.where(player_id: player.id).pluck(:service, :figure, :percentile).to_h { |service, *standing| [ service, standing ] }
      seats = current_seats(player)
      rows = Services::KEYS.map { |service| Row.new(service, grades[service], *standings.fetch(service, [ nil, nil ]), seats[service]) }
      Star.new(title, (title.service if title.respond_to?(:service)), held.service, held.post.nil? && grades.any?, rows)
    end

    def self.current_seats(player)
      ServiceSeat.where(player_id: player.id, season_number: ServiceSeat.maximum(:season_number)).pluck(:service, :season_number).to_h
    end
    private_class_method :current_seats
  end
end
