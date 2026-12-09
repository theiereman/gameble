# Counts an event in Sentry; a failing metric is reported and never breaks the event.
module MetricRecorder
  def self.record(event, counter:, attributes: nil, amount: nil)
    count(counter, attributes)
    name, field = amount
    Sentry::Metrics.distribution(name, event.data.fetch(field), unit: "picoin") if name
  rescue StandardError => error
    Rails.error.report(error, handled: true)
  end

  def self.count(name, attributes)
    Sentry::Metrics.count(name, attributes:)
  rescue StandardError => error
    Rails.error.report(error, handled: true)
  end
end
