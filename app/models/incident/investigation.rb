class Incident::Investigation
  attr_reader :incident, :entries

  def initialize(incident, steps)
    @incident = incident
    @entries = []
    @predictions = {}
    Array.wrap(steps).grep(String).uniq.each do |key|
      break if finished?
      pending ? predict(key) : take(key)
    end
  end

  def steps = entries.flat_map { [ it.key, prediction_for(it)&.key ].compact }
  def prediction_for(entry) = @predictions[entry.key]
  def pending = (entries.last if !finished? && awaiting_prediction?(entries.last))
  def revealed?(entry) = finished? || !awaiting_prediction?(entry)
  def readings_at(place)
    checks.select { revealed?(it) && in_effect?(it) }.filter_map do |check|
      key = check.place == place ? "tag" : "tag_#{place}"
      incident.t("checks.#{check.key}.#{key}") if incident.t?("checks.#{check.key}.#{key}")
    end
  end

  def checks_at(place)
    return [] if finished? || pending
    available = incident.watch? ? [ next_expert_check ].compact : remaining_checks
    available.select { it.place == place }
  end

  def next_expert_check = incident.expert_checks.find { !checked?(it.key) }
  def checks = entries.grep(Incident::Check)
  def interruption = (checks.last if !finished? && checks.last&.interrupts?)
  def diagnoses = entries.grep(Incident::Diagnosis)
  def verdict = diagnoses.last
  def checked?(key) = checks.any? { it.key == key }
  def read?(key) = checks.any? { it.key == key && revealed?(it) }
  def remaining_checks = incident.checks - entries
  def remaining_diagnoses = incident.diagnoses - entries

  def correct?(diagnosis) = diagnosis.key == incident.answer
  def solved? = !!verdict && correct?(verdict)
  def dangerous? = checks.any?(&:dangerous)
  def out_of_time? = !solved? && !dangerous? && minutes_spent > incident.deadline
  def finished? = solved? || dangerous? || out_of_time?
  def guess? = solved? && !incident.evidence.all? { checked?(it) }

  def outcome
    if solved? then incident.watch? ? "watched" : "solved"
    elsif dangerous? then "dangerous"
    elsif out_of_time? then "out_of_time"
    end
  end

  def minutes_spent = checks.sum(&:minutes) + diagnoses.count { !correct?(it) } * Incident::PENALTY_MINUTES
  def minutes_left = [ incident.deadline - minutes_spent, 0 ].max

  private
    def in_effect?(check)
      check.interrupts? ? check == interruption : !interruption&.replaces&.include?(check.key)
    end

    def take(key)
      step = incident.step(key)
      @entries << step if step && !premature?(step)
    end

    def premature?(step) = incident.watch? && step.is_a?(Incident::Diagnosis) && next_expert_check.present?

    def predict(key)
      prediction = pending.predictions.find { it.key == key }
      @predictions[pending.key] = prediction if prediction
    end

    def awaiting_prediction?(entry)
      entry.is_a?(Incident::Check) && entry.predictable? && !@predictions.key?(entry.key)
    end
end
