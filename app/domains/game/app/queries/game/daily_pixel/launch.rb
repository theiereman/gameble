module Game
  module DailyPixel
    module Launch
      def self.on = Rails.configuration.x.daily_pixel.launch_on

      def self.open?(date) = on.nil? || date >= on

      def self.pending?(now = Time.current) = !open?(now.utc.to_date)
    end
  end
end
