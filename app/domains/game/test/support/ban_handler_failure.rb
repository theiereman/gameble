# Makes Game's handling of a ban fail, for the tests of its rollback.
module BanHandlerFailure
  def with_failing_ban_handler
    handler = Game::Handlers::PlayerBanned
    original = handler.method(:call)
    handler.define_singleton_method(:call) { |_event| raise "the handler failed" }
    yield
  ensure
    handler.define_singleton_method(:call, original)
  end
end
