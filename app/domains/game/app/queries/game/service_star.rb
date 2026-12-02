module Game
  module ServiceStar
    Row = Data.define(:service, :grade, :figure, :percentile)

    Star = Data.define(:title, :worn_service, :rows) do
      def measured? = rows.all?(&:percentile)
    end

    def self.for(player, viewer)
      return unless Visibility.visible?(viewer, player)

      title = WornTitle.call(player)
      grades = ServiceGrade.where(player_id: player.id).pluck(:service, :grade).to_h
      standings = ServiceStanding.where(player_id: player.id).pluck(:service, :figure, :percentile).to_h { |service, *standing| [ service, standing ] }
      rows = Services::KEYS.map { |service| Row.new(service, grades[service], *standings.fetch(service, [ nil, nil ])) }
      Star.new(title, (title.service if title.is_a?(WornTitle::Post)), rows)
    end
  end
end
