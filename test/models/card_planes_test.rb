require "test_helper"

class CardPlanesTest < ActiveSupport::TestCase
  IMAGES = Rails.root.join("app/frontend/images/card-planes")
  OUTLINE = [ 4 * 125, 4 * 128 ].freeze
  COLORS_HEIGHT = 128

  test "every image holds the outlines of its planes side by side above their colours, and none is left without depths" do
    assert_equal CardPlanes::DEPTHS.keys.sort, IMAGES.glob("*.webp").map { it.basename(".webp").to_s }.sort

    CardPlanes::DEPTHS.each do |slug, depths|
      width, height = lossless_webp_size(IMAGES.join("#{slug}.webp"))
      assert_equal [ OUTLINE.first * depths.size, OUTLINE.last + COLORS_HEIGHT ], [ width, height ], slug
      assert depths.all? { it.between?(-7, 7) }, slug
    end
  end

  private
    def lossless_webp_size(path)
      bits = path.binread(4, 21).unpack1("V")
      [ (bits & 0x3FFF) + 1, ((bits >> 14) & 0x3FFF) + 1 ]
    end
end
