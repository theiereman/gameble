# The events published so far.
module PublishedEvents
  def events_of_type(type) = Rails.configuration.event_store.read.of_type(type).to_a
end
