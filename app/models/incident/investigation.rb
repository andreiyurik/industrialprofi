class Incident::Investigation
  attr_reader :incident, :entries

  def initialize(incident, steps)
    @incident = incident
    @entries = []
    Array.wrap(steps).grep(String).uniq.each do |key|
      break if finished?
      step = incident.step(key) or next
      @entries << step
    end
  end

  def steps = entries.map(&:key)
  def checks = entries.grep(Incident::Check)
  def diagnoses = entries.grep(Incident::Diagnosis)
  def verdict = diagnoses.last
  def checked?(key) = checks.any? { it.key == key }
  def remaining_checks = incident.checks - entries
  def remaining_diagnoses = incident.diagnoses - entries

  def correct?(diagnosis) = diagnosis.key == incident.answer
  def solved? = !!verdict && correct?(verdict)
  def dangerous? = checks.any?(&:dangerous)
  def out_of_time? = !solved? && !dangerous? && minutes_spent > incident.deadline
  def finished? = solved? || dangerous? || out_of_time?
  def guess? = solved? && !incident.evidence.all? { checked?(it) }

  def outcome
    if solved? then "solved"
    elsif dangerous? then "dangerous"
    elsif out_of_time? then "out_of_time"
    end
  end

  def minutes_spent = checks.sum(&:minutes) + diagnoses.count { !correct?(it) } * Incident::PENALTY_MINUTES
  def minutes_left = [ incident.deadline - minutes_spent, 0 ].max
end
