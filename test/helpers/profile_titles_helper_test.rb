require "test_helper"

class ProfileTitlesHelperTest < ActionView::TestCase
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

  test "de elides before a post starting with a vowel" do
    I18n.with_locale(:fr) do
      assert_equal "d'Archiviste", post_after_de("Archiviste")
      assert_equal "de Comptable", post_after_de("Comptable")
    end
  end
end
