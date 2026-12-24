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

  test "every key the registry points at exists" do
    Incident.all.each do |incident|
      checks = incident.checks.map(&:key)

      assert_includes incident.diagnoses.map(&:key), incident.answer
      assert_empty (incident.evidence + incident.expert_route + incident.diagnoses.flat_map(&:proofs)) - checks
      assert_empty checks & incident.diagnoses.map(&:key)
    end
  end
end
