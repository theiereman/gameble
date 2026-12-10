# Marks the span in which the event store runs synchronous handlers: a handler never publishes.
module EventHandling
  class PublishedFromHandler < StandardError; end

  KEY = :gameble_handling_event

  def self.active? = ActiveSupport::IsolatedExecutionState[KEY] == true

  def self.within
    was = ActiveSupport::IsolatedExecutionState[KEY]
    ActiveSupport::IsolatedExecutionState[KEY] = true
    yield
  ensure
    ActiveSupport::IsolatedExecutionState[KEY] = was
  end

  class Scheduler < RubyEventStore::SyncScheduler
    def call(subscriber, event, record)
      EventHandling.within { super }
    end
  end
end
