require "test_helper"

# `i18n-tasks` cannot see the dynamic errors.<domain>.<code> keys, so every
# code an operation fails with is checked here, in both languages.
class FailureMessagesTest < ActiveSupport::TestCase
  FAILURE_CODE = /\bFailure\(\s*:(\w+)/

  def failure_codes(domain)
    directories = domain == "game" ? %w[game market] : [ domain ]
    Dir[*directories.map { Rails.root.join("app/domains/#{it}/app/operations/**/*.rb").to_s }].flat_map { File.read(it).scan(FAILURE_CODE).flatten }.uniq.sort
  end

  %w[accounts catalog game steam].each do |domain|
    test "every failure code of the #{domain} operations has its message in English and French" do
      missing = %i[en fr].flat_map do |locale|
        failure_codes(domain).reject { I18n.exists?("errors.#{domain}.#{it}", locale) }.map { "#{locale}: errors.#{domain}.#{it}" }
      end

      assert_empty missing
    end
  end

  test "the scan finds the failure codes it is meant to check" do
    assert_includes failure_codes("accounts"), "invalid_release_version"
    assert_includes failure_codes("game"), "player_required"
  end
end
