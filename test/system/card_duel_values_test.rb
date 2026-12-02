require "application_system_test_case"
require_relative "../support/catalog_seeds"
require_relative "../support/game_packs"
require_relative "../support/steam_sign_in"

class CardDuelValuesTest < ApplicationSystemTestCase
  include CatalogSeeds
  include GamePacks
  include SteamSignIn

  test "a card face in the collection grid shows ATQ on the left and DEF on the right, and a dash without a review count" do
    season = publish_sets_draft
    player = accounts_players(:player)
    reviewed, unreviewed = Catalog::CardSeason.where(season_id: season.id).order(:id).first(2)
    unreviewed.update_columns(review_count: nil, duel_attack: nil, duel_defence: nil)
    [ reviewed, unreviewed ].each { Game::Holding.create!(player_id: player.id, card_season_id: it.id, quantity: 1) }
    sign_in_browser(player.steam_id)

    visit library_cards_path(locale: :en)

    reviewed_face = find(".collection-grid a.card-link[href*='/cards/#{reviewed.card.slug}/'] .card__duel")
    assert_equal "ATK #{reviewed.duel_attack} DEF #{reviewed.duel_defence}", reviewed_face.text.squish
    assert_equal [ "ATK", "DEF" ], reviewed_face.all(".card__duel-value", minimum: 2).map { it.text.split.first }
    assert_selector ".collection-grid a.card-link[href*='/cards/#{unreviewed.card.slug}/'] .card__duel", text: "ATK —"
  end
end
