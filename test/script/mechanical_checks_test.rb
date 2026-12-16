require "test_helper"
require "open3"
require "tmpdir"

# The two repository checks run against a temporary directory with one planted offender each.
class MechanicalChecksTest < ActiveSupport::TestCase
  PLANNING_REFERENCES = Rails.root.join("script/check_planning_references")
  FILE_SIZES = Rails.root.join("script/check_file_sizes")
  OPERATION_STEPS = Rails.root.join("script/check_operation_steps")
  CROSS_DOMAIN_WRITES = Rails.root.join("script/check_cross_domain_writes")
  FRIENDSHIP_REFERENCES = Rails.root.join("script/check_friendship_references")
  PACKAGE_TODO = Rails.root.join("script/check_package_todo")

  setup { @dir = Dir.mktmpdir }
  teardown { FileUtils.remove_entry(@dir) }

  test "planning references are reported with their file and line" do
    write("app/model.rb", "class Model\n  # see #{"AD"}-7\nend\n")

    output, status = run_check(PLANNING_REFERENCES)

    assert_not status.success?
    assert_includes output, "app/model.rb:2:"
  end

  test "every kind of planning reference is caught" do
    [ %w[CAP -3], %w[R -12], [ "story", " 4.1" ], [ "epic", " 9" ], %w[DESIGN .md], %w[EXPERIENCE .md] ].map(&:join).each_with_index do |reference, index|
      write("lib/file_#{index}.rb", "# #{reference}\n")
    end

    output, = run_check(PLANNING_REFERENCES)

    assert_equal 6, output.lines.grep(%r{lib/file_}).size
  end

  test "clean files pass the planning references check" do
    write("app/clean.rb", "class Clean; end\n# the epic of a hero, a story about nothing\n")

    _, status = run_check(PLANNING_REFERENCES)

    assert status.success?
  end

  test "a TypeScript file over 400 lines is reported" do
    write("app/big.ts", "const a = 1\n" * 401)
    write("app/fine.ts", "const a = 1\n" * 400)

    output, status = run_check(FILE_SIZES)

    assert_not status.success?
    assert_includes output, "app/big.ts: 401 lines"
    assert_not_includes output, "fine.ts"
  end

  test "a stylesheet is limited to 500 lines" do
    write("app/big.css", ".a {}\n" * 501)
    write("app/fine.css", ".a {}\n" * 500)

    output, = run_check(FILE_SIZES)

    assert_includes output, "app/big.css"
    assert_not_includes output, "fine.css"
  end

  test "a view and a script are limited to 300 lines" do
    write("app/views/big.html.erb", "<p></p>\n" * 301)
    write("app/views/fine.html.erb", "<p></p>\n" * 300)
    write("app/views/big.js", "const a = 1\n" * 301)

    output, = run_check(FILE_SIZES)

    assert_includes output, "app/views/big.html.erb"
    assert_includes output, "app/views/big.js"
    assert_not_includes output, "fine.html.erb"
  end

  test "tests and generated schemas are exempt from the size limit" do
    write("test/big_test.rb", "x = 1\n" * 500)
    write("app/big.test.ts", "const a = 1\n" * 500)
    write("db/schema.rb", "x = 1\n" * 500)
    write("db/queue_schema.rb", "x = 1\n" * 500)
    write("script/tool.mjs", "const a = 1\n" * 500)

    _, status = run_check(FILE_SIZES)

    assert status.success?
  end

  test "an operation called without step is reported, one called through step is not" do
    write("app/domains/game/app/operations/game/inner.rb", "module Game\n  class Inner < Operation\n    def call = Success()\n  end\nend\n")
    write("app/domains/game/app/operations/game/outer.rb", <<~RUBY)
      module Game
        class Outer < Operation
          def call
            step Inner.new.call
            Inner.new.call.value!
            Inner.new.call.value_or(nil)
            Inner.new.call
            Success()
          end
        end
      end
    RUBY

    output, status = run_check(OPERATION_STEPS, "--check")

    assert_not status.success?
    assert_equal [ 5, 6, 7 ], output.scan(%r{outer\.rb:(\d+):}).flatten.map(&:to_i)
  end

  test "a write chained on another domain's constant is reported, a read or an own write is not" do
    write("app/domains/game/app/queries/game/bad.rb", "module Game\n  module Bad\n    def self.call = Catalog::CardSeasonFacts.call.where(id: 1).update_all(rarity: nil)\n  end\nend\n")
    write("app/domains/game/app/queries/game/read.rb", "module Game\n  module Read\n    def self.call = Catalog::CardSeasonFacts.call.where(id: 1).pluck(:id)\n  end\nend\n")
    write("app/domains/game/app/models/game/own.rb", "module Game\n  class Own\n    def self.call = Game::Pack.where(id: 1).delete_all\n  end\nend\n")
    write("app/controllers/bad_controller.rb", "class BadController\n  def call = Accounts::PlayerDirectory.call.first.save!\n  def other = Accounts::PlayerDirectory.call.create!(role: 1)\nend\n")

    output, status = run_check(CROSS_DOMAIN_WRITES, @dir)

    assert_not status.success?
    assert_equal %w[app/controllers/bad_controller.rb:2 app/controllers/bad_controller.rb:3 app/domains/game/app/queries/game/bad.rb:3], output.scan(%r{^(app/\S+\.rb:\d+):}).flatten.sort
  end

  test "a file outside the allowlist reading friendships is reported, an allowed file and a test are not" do
    write("app/controllers/bad_controller.rb", "class BadController\n  def index = Game::Friendship.count\nend\n")
    write("app/domains/game/app/queries/game/connections.rb", "Friendship.count\n")
    write("app/domains/game/test/some_test.rb", "Friendship.count\n")

    output, status = run_check(FRIENDSHIP_REFERENCES, @dir)

    assert_not status.success?
    assert_equal %w[app/controllers/bad_controller.rb:2], output.scan(%r{^(app/\S+\.rb:\d+):}).flatten
  end

  test "the tree reads friendships only where allowed" do
    _, status = run_check(FRIENDSHIP_REFERENCES, Rails.root.to_s)

    assert status.success?
  end

  test "a package todo that grew since the base is reported, one that shrank or held is not" do
    write("app/domains/game/package_todo.yml", package_todo("app/a.rb", "app/b.rb"))
    commit_all

    write("app/domains/game/package_todo.yml", package_todo("app/a.rb", "app/b.rb", "app/c.rb"))
    output, status = run_check(PACKAGE_TODO, "HEAD")

    assert_not status.success?
    assert_includes output, "grew from 2 to 3"

    write("app/domains/game/package_todo.yml", package_todo("app/a.rb"))
    write("package_todo.yml", package_todo("app/z.rb"))
    _, status = run_check(PACKAGE_TODO, "HEAD")

    assert status.success?
  end

  private

  def package_todo(*files)
    { "app/domains/catalog" => { "::Catalog::Card" => { "violations" => [ "privacy" ], "files" => files } } }.to_yaml
  end

  def commit_all
    git = %w[git -c user.name=test -c user.email=test@example.com]
    Open3.capture2e("git", "init", "-q", chdir: @dir)
    Open3.capture2e(*git, "add", ".", chdir: @dir)
    Open3.capture2e(*git, "commit", "-q", "-m", "base", chdir: @dir)
  end

  def write(path, content)
    full = File.join(@dir, path)
    FileUtils.mkdir_p(File.dirname(full))
    File.write(full, content)
  end

  def run_check(script, *arguments)
    Open3.capture2e(script.to_s, *(arguments.presence || %w[.]), chdir: @dir)
  end
end
