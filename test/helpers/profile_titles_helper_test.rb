require "test_helper"

class ProfileTitlesHelperTest < ActionView::TestCase
  include BottomSheetHelper
  include PublicProfilesHelper

  setup { controller.request.path_parameters[:locale] = "en" }

  def hotwire_native_app? = @native

  def title = Game::WornTitle::Post.new("archives", 2)

  test "a post and a staff title read alone in English" do
    I18n.with_locale(:en) do
      assert_equal "Junior Archivist", profile_title_text(Game::WornTitle::Post.new("archives", 2))
      assert_equal "Archives Curator", profile_title_text(Game::WornTitle::Staff.new("administrator"))
      assert_equal "Officer", profile_title_text(Game::WornTitle::Staff.new("moderator"))
    end
  end

  test "a post and a staff title read alone in French" do
    I18n.with_locale(:fr) do
      assert_equal "Responsable de la Bourse", profile_title_text(Game::WornTitle::Post.new("bourse", 5))
      assert_equal "Conservateur des Archives", profile_title_text(Game::WornTitle::Staff.new("administrator"))
      assert_equal "Officier", profile_title_text(Game::WornTitle::Staff.new("moderator"))
    end
  end

  test "a seat reads as its Direction, in gold" do
    I18n.with_locale(:fr) do
      assert_equal "Direction de l'Exploration", profile_title_text(Game::WornTitle::Seat.new("exploration"))
      assert_dom_equal '<span class="profile-title feed__rank profile-title--seat">Direction des Archives</span>',
        active_title_tag(Game::WornTitle::Seat.new("archives"), class_name: "feed__rank")
    end
    I18n.with_locale(:en) do
      assert_equal "Director of the Exchange", profile_title_text(Game::WornTitle::Seat.new("bourse"))
      assert_dom_equal '<span class="profile-title">Junior Archivist</span>', active_title_tag(Game::WornTitle::Post.new("archives", 2))
    end
  end

  test "de elides before a post starting with a vowel" do
    I18n.with_locale(:fr) do
      assert_equal "d'Archiviste", post_after_de("Archiviste")
      assert_equal "de Comptable", post_after_de("Comptable")
    end
  end

  test "a title whose owner the viewer may see links to their star, opened in the sheet, and is plain text otherwise" do
    owner = accounts_players(:player)
    owner.update_columns(persona_name: "Lea")

    I18n.with_locale(:en) do
      render html: active_title_tag(title, class_name: "feed__rank")
      assert_select "span.profile-title.feed__rank", "Junior Archivist"
      assert_select "a", false

      render html: active_title_tag(title, class_name: "feed__rank", star: owner)
      assert_select "a.profile-title.profile-title--link.feed__rank[href=?][aria-haspopup=dialog][aria-label=?][data-bottom-sheet-opens=service-star-sheet]",
        brother_services_path(token: owner.token), "Junior Archivist, see Lea's services", "Junior Archivist"
    end
  end

  test "in the app the title is a plain link to the star's page" do
    @native = true

    render html: active_title_tag(title, star: accounts_players(:player))

    assert_select "a.profile-title[href=?]", brother_services_path(token: accounts_players(:player).token)
    assert_select "[data-bottom-sheet-opens], [aria-haspopup]", false
  end
end
