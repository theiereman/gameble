module Game
  module Squads
    module Crest
      SHAPES = %w[shield round hexagon diamond banner square].freeze
      PATTERNS = %w[plain stripes chevron checks dots diagonal].freeze
      COLORS = %w[grey jade sky violet gold lime orange glacier deep night].freeze
      ICONS = %w[fleur eagle stag tower crown cross swords star].freeze
      ICON_COLORS = (%w[white] + COLORS).freeze

      DEFAULT = { shape: "shield", pattern: "plain", color_1: "deep", color_2: "gold", icon: "star", icon_color: "white" }.freeze

      def self.valid?(shape:, pattern:, color_1:, color_2:, icon:, icon_color:)
        SHAPES.include?(shape) && PATTERNS.include?(pattern) && COLORS.include?(color_1) && COLORS.include?(color_2) && ICONS.include?(icon) && ICON_COLORS.include?(icon_color)
      end

      def self.columns(crest = DEFAULT)
        { crest_shape: crest[:shape], crest_pattern: crest[:pattern], crest_color_1: crest[:color_1], crest_color_2: crest[:color_2], crest_icon: crest[:icon], crest_icon_color: crest[:icon_color] }
      end
    end
  end
end
