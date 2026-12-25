require "test_helper"

class IncidentTest < ActiveSupport::TestCase
  setup { @incident = Incident.find("nasos-stoit") }

  test "the technician's route solves it within ten minutes" do
    investigation = @incident.investigate(%w[inputs terminal button broken_wire])

    assert investigation.solved?
    assert_not investigation.guess?
    assert_equal 10, investigation.minutes_spent
  end

  test "a right answer without the two measurements is a guess" do
    assert @incident.investigate(%w[inputs broken_wire]).guess?
  end

  test "a wrong diagnosis costs five minutes and lets the run go on" do
    investigation = @incident.investigate(%w[dry_run terminal])

    assert_not investigation.finished?
    assert_equal 8, investigation.minutes_spent
  end

  test "the jumper ends the run and nothing after it counts" do
    investigation = @incident.investigate(%w[jumper broken_wire])

    assert investigation.dangerous?
    assert_not investigation.solved?
    assert_equal %w[jumper], investigation.steps
  end

  test "exactly forty minutes is still in time and more is not" do
    assert_not @incident.investigate(%w[module lt1 coil]).finished?

    late = @incident.investigate(%w[module lt1 coil inputs broken_wire])
    assert late.out_of_time?
    assert_equal %w[module lt1 coil inputs], late.steps
  end

  test "unknown, repeated and non-string steps are dropped" do
    assert_equal %w[inputs], @incident.investigate([ "nope", "inputs", "inputs", { "a" => "b" }, nil, [ "lt1" ] ]).steps
    assert_empty @incident.investigate("nope").steps
    assert_empty @incident.investigate({ "0" => "inputs" }).steps
    assert_empty @incident.investigate(nil).steps
  end

  test "a prediction is only taken right after its own check" do
    incident = Incident.find("ekran-vret")

    assert_empty incident.investigate(%w[loop:ma147]).steps
    assert_equal %w[loop], incident.investigate(%w[loop channel scale_range]).steps
    assert_equal %w[loop loop:ma133 scale_range], incident.investigate(%w[loop loop:nope loop:ma133 loop:ma147 scale_range]).steps
  end

  test "a wrong prediction costs nothing" do
    incident = Incident.find("ekran-vret")

    assert_equal 5, incident.investigate(%w[loop loop:ma107]).minutes_spent
  end

  test "running out of time leaves no question behind" do
    investigation = Incident.find("ekran-vret").investigate(%w[swap loop])

    assert investigation.out_of_time?
    assert_nil investigation.pending
  end

  test "a disconnected sensor hides its own readings only until the next check" do
    incident = Incident.find("posle-dozhdya")
    interrupted = incident.investigate(%w[loop disconnect])
    restored = incident.investigate(%w[loop disconnect box])

    assert_equal [ incident.t("checks.disconnect.tag_terminals") ], interrupted.readings_at("terminals")
    assert_equal [ incident.t("checks.loop.tag") ], restored.readings_at("terminals")
    assert_nil restored.interruption
  end

  test "a watched callout gives its verdict only after every measurement" do
    incident = Incident.find("uroven-propal")

    assert_empty incident.investigate(%w[broken_cable]).entries
    assert incident.investigate(incident.expert_route + %w[broken_cable]).solved?
  end

  test "every key the registry points at exists" do
    Incident.all.each do |incident|
      assert_includes Incident::MODES, incident.mode
      assert_includes Incident.all, incident.following if incident.following_slug
      incident.checks.select(&:predictable?).each { assert_includes it.options, it.expected }
      checks = incident.checks.map(&:key)

      assert_includes incident.diagnoses.map(&:key), incident.answer
      assert_empty (incident.evidence + incident.expert_route + incident.diagnoses.flat_map(&:proofs)) - checks
      assert_empty checks & incident.diagnoses.map(&:key)
    end
  end
end
