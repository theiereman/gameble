require "test_helper"

class Game::CrestPiecesTest < ActiveSupport::TestCase
  PIXEL_ART = Rails.root.join("app/frontend/images/pixel")

  test "every shape, pattern and icon of the crest constant has its exported file" do
    patterns = Game::Squads::Crest::SHAPES.product(Game::Squads::Crest::PATTERNS - %w[plain]).map { |shape, pattern| "crest-pattern-#{shape}-#{pattern}" }
    files = Game::Squads::Crest::SHAPES.map { "crest-shape-#{it}" } + Game::Squads::Crest::ICONS.map { "crest-icon-#{it}" } + patterns

    assert_equal [], files.reject { PIXEL_ART.join("#{it}.svg").file? }
  end

  test "every colour of the palette has its swatch class" do
    stylesheet = Rails.root.join("app/frontend/styles/crest.css").read

    assert_equal [], Game::Squads::Crest::COLORS.reject { stylesheet.match?(/\.crest-swatch--#{it}\s*\{/) }
  end
end
