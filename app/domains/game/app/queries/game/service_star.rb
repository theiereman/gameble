module Game
  module ServiceStar
    Row = Data.define(:service, :grade, :figure, :percentile, :seat_season)

    Star = Data.define(:title, :worn_service, :rows) do
      def measured? = rows.all?(&:percentile)
    end

    def self.for(player, viewer)
      return unless Visibility.visible?(viewer, player)

      title = WornTitle.call(player)
      grades = ServiceGrade.where(player_id: player.id).pluck(:service, :grade).to_h
      standings = ServiceStanding.where(player_id: player.id).pluck(:service, :figure, :percentile).to_h { |service, *standing| [ service, standing ] }
      seats = current_seats(player)
      rows = Services::KEYS.map { |service| Row.new(service, grades[service], *standings.fetch(service, [ nil, nil ]), seats[service]) }
      Star.new(title, (title.service if title.respond_to?(:service)), rows)
    end

    def self.current_seats(player)
      season_number = Catalog::Season.published.maximum(:number)
      ServiceSeat.where(player_id: player.id, season_number:).pluck(:service, :season_number).to_h
    end
    private_class_method :current_seats
  end
end
