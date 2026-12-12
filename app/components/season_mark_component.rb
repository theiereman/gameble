class SeasonMarkComponent < ViewComponent::Base
  def self.label(season) = "S#{season}"

  def initialize(season:, **html_options)
    @season = Integer(season)
    @html_options = html_options
  end

  private
    def name = t("season_mark.title", season: @season)

    def data = { tip: name }.merge(@html_options.fetch(:data, {}))

    def classes
      [ "season-mark", @html_options[:class] ].compact.join(" ")
    end
end
