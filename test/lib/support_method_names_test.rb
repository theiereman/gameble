require "test_helper"
require "prism"

# Support modules are mixed into the same test classes, where Ruby silently lets the last one included win a method name.
class SupportMethodNamesTest < ActiveSupport::TestCase
  SUPPORT_FILES = "{app/domains/*/test/support,test/support}/**/*.rb"

  test "no two support modules define the same method name" do
    definitions = Rails.root.glob(SUPPORT_FILES).flat_map { |file| mixed_in_methods(file) }
    assert_not_empty definitions

    clashes = definitions.group_by(&:first).select { |_name, found| found.size > 1 }
      .map { |name, found| "#{name}: #{found.map(&:last).join(", ")}" }

    assert_empty clashes, "give each behaviour its own name, defined in one module"
  end

  private

  # [ method name, "Module (file)" ] of each instance method written in a module of the file.
  def mixed_in_methods(file)
    modules_in(Prism.parse_file(file.to_s).value).flat_map do |node|
      owner = "#{node.constant_path.slice} (#{file.relative_path_from(Rails.root)})"
      Array(node.body&.body).grep(Prism::DefNode).reject(&:receiver).map { [ it.name, owner ] }
    end
  end

  def modules_in(node)
    found = node.compact_child_nodes.flat_map { modules_in(it) }
    node.is_a?(Prism::ModuleNode) ? [ node, *found ] : found
  end
end
