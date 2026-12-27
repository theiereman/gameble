require "test_helper"

class CardPlanesTest < ActiveSupport::TestCase
  IMAGES = Rails.root.join("app/frontend/images/card-planes")
  PLANE = [ 125, 128 ].freeze

  test "every image holds its planes side by side, and none is left without depths" do
    assert_equal CardPlanes::DEPTHS.keys.sort, IMAGES.glob("*.png").map { it.basename(".png").to_s }.sort

    CardPlanes::DEPTHS.each do |slug, depths|
      width, height = IMAGES.join("#{slug}.png").binread(8, 16).unpack("NN")
      assert_equal [ PLANE.first * depths.size, PLANE.last ], [ width, height ], slug
      assert depths.all? { it.between?(-7, 7) }, slug
    end
  end
end
