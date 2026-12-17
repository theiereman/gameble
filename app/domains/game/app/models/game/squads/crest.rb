module Game
  module Squads
    module Crest
      SHAPES = %w[shield round hexagon diamond banner square].freeze
      PATTERNS = %w[plain stripes chevron checks dots diagonal].freeze
      COLORS = %w[grey jade sky violet gold lime orange glacier deep night].freeze
      ICONS = %w[fleur eagle stag tower crown cross swords star].freeze

      DEFAULT = { shape: "shield", pattern: "plain", color_1: "deep", color_2: "gold", icon: "star" }.freeze

      def self.valid?(shape:, pattern:, color_1:, color_2:, icon:)
        SHAPES.include?(shape) && PATTERNS.include?(pattern) && COLORS.include?(color_1) && COLORS.include?(color_2) && ICONS.include?(icon)
      end

      def self.columns(crest = DEFAULT)
        { crest_shape: crest[:shape], crest_pattern: crest[:pattern], crest_color_1: crest[:color_1], crest_color_2: crest[:color_2], crest_icon: crest[:icon] }
      end
    end
  end
end
