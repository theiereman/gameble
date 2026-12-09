require "test_helper"

# The ways around the read-only guard are a closed list: a controller that skips it,
# or that does not inherit it, fails this test unless named here with its reason.
class ReadOnlyGuardExceptionsTest < ActiveSupport::TestCase
  SKIPPING_THE_GUARD = {
    "DevSignInsController" => "development-only sign-in, whose routes do not exist in production"
  }.freeze

  OUTSIDE_APPLICATION_CONTROLLER = {
    "ViewComponentsController" => "the view_component gem's preview pages, development only",
    "ViewComponentsSystemTestController" => "the view_component gem's system test pages, test only"
  }.freeze

  ENGINE_NAMESPACES = %w[Rails:: ActiveStorage:: ActionMailbox:: MissionControl:: Turbo::].freeze

  SOURCE_PATTERNS = [ /skip_around_action[^\n]*read_only_unless_writing/, /while_preventing_writes/, /prevent_writes:\s*false/ ].freeze

  def guard_callbacks(controller)
    controller._process_action_callbacks.select { it.filter == :read_only_unless_writing }
  end

  def conditioned?(callback)
    %i[@if @unless].any? { callback.instance_variable_get(it).present? }
  end

  def rails_testing_controller?(controller)
    Object.const_source_location(controller.name)&.first.to_s.include?("/gems/actionview-")
  end

  def controllers
    Rails.application.eager_load!
    ApplicationController.descendants.reject { it.name.nil? }
  end

  test "every controller keeps the read-only guard, but those named in the list" do
    unguarded = controllers.reject { guard_callbacks(it).any? && guard_callbacks(it).none? { |callback| conditioned?(callback) } }

    assert_equal SKIPPING_THE_GUARD.keys.sort, unguarded.map(&:name).sort,
      "a controller skips the read-only guard (or only for some actions) without being listed, or a listed one no longer does"
  end

  test "every controller of the app inherits the guard from ApplicationController" do
    outside = ActionController::Base.descendants.reject { it.name.nil? || it <= ApplicationController || rails_testing_controller?(it) }
      .map(&:name).reject { |name| name.start_with?(*ENGINE_NAMESPACES) }

    assert_empty outside - OUTSIDE_APPLICATION_CONTROLLER.keys
  end

  test "no controller source turns the write guard off but the listed ones" do
    offenders = Dir[Rails.root.join("app/controllers/**/*.rb")].select do |path|
      SOURCE_PATTERNS.any? { it.match?(File.read(path)) }
    end.map { File.basename(it, ".rb").camelize }

    assert_equal SKIPPING_THE_GUARD.keys.map { it.demodulize }.sort, offenders.sort
  end
end
