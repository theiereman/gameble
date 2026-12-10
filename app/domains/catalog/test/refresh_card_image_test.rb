require "test_helper"

# Catalog::RefreshCardImage: one card's cover address replaced by a new valid one,
# an event only when it changed.
class Catalog::RefreshCardImageTest < ActiveSupport::TestCase
  NEW_URL = "https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/400/library_capsule.jpg".freeze

  def refresh(card_id, image_url)
    Catalog::RefreshCardImage.new.call(card_id:, image_url:)
  end

  def refreshed_events(card)
    Rails.configuration.event_store.read.stream("Catalog::Card$#{card.id}").of_type(Catalog::CardImageRefreshed).to_a
  end

  test "a changed address replaces the card's image and publishes one event" do
    card = catalog_cards(:portal)

    result = refresh(card.id, NEW_URL)

    assert_equal :refreshed, result.value!
    assert_equal NEW_URL, card.reload.image_url
    assert_equal [ { card_id: card.id } ], refreshed_events(card).map(&:data)
  end

  test "an unchanged address writes nothing and publishes nothing" do
    card = catalog_cards(:portal)

    assert_equal :unchanged, refresh(card.id, card.image_url).value!
    assert_empty refreshed_events(card)
  end

  test "an unknown card is refused" do
    assert_equal :card_not_found, refresh(0, NEW_URL).failure
  end

  test "an address that is not a valid https address is refused and the image stays" do
    card = catalog_cards(:portal)

    [ nil, "", "  ", "not a url", "http://images.example.test/a.jpg", "https://", 12 ].each do |image_url|
      assert_equal :invalid_image_url, refresh(card.id, image_url).failure, image_url.inspect
    end
    assert_equal "https://images.example.test/400.jpg", card.reload.image_url
    assert_empty refreshed_events(card)
  end
end
