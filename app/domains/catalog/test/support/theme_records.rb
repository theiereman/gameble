require_relative "row_digests"

# Themes and the tags classified under them.
module ThemeRecords
  include RowDigests

  def theme_count = Catalog::Theme.count
  def theme_of_key(key) = Catalog::Theme.find_by!(key:)
  def classification_of_tag(tag_key) = Catalog::TagClassification.find_by(tag_key:)
  def theme_digests = digests_of(Catalog::Theme, Catalog::TagClassification)
end
