# frozen_string_literal: true

# The plugin's session-start hook (hooks/hooks.json): when a Claude Code session starts, resumes or is cleared in a
# project with a spec, what waits there and what to do with it, in less than Claude Code shows of a hook; in a project
# without one, nothing; and never an exit code that would stop the session, also when the spec does not load.
# Claude Code is not needed: the command of hooks.json runs with sh, as Claude Code runs it, with the variables Claude
# Code gives it. The path holds only a stub ruby written here, so mise is never asked.
# Run: ruby test/hook_test.rb   (TMPDIR decides where the files go)

require "minitest/autorun"
require "fileutils"
require "json"
require "open3"
require "rbconfig"
require "stringio"
require "tmpdir"
require_relative "../lib/vademecum/command_line"

class HookTest < Minitest::Test
  ROOT   = File.expand_path("..", __dir__)
  HOOKS  = File.join(ROOT, "hooks", "hooks.json")
  SCRIPT = File.join(ROOT, "hooks", "session-start")
  SH     = ENV.fetch("PATH").split(File::PATH_SEPARATOR).map { File.join(it, "sh") }.find { File.executable?(it) }
  HEAD   = "What follows is the status of this project's business spec, in vademecum/ (vademecum status):"
  ASK    = "Below is what waits. Tell the person, and ask about it in this order: first put the open questions to " \
           "them, a few at a time, in the order they are listed (the aim is that none stays open): those under " \
           "\"Assumed without the owner\" first, to confirm, or to say what holds instead; then the others, each " \
           "with the answer you recommend and why, where you have one; a recommendation is not an answer: build " \
           "nothing on it; then ask whether each scenario in progress is finished; then whether to go on with the " \
           "drafts."
  FAILED = "Tell the person that vademecum could not say what waits, and why (below)."
  SHOWN  = 10_000   # what Claude Code shows the agent of what a hook prints; beyond it, only a short preview
  NOTES  = <<~RUBY
    product :notes, "a team's notes"
    actor :writer, "somebody who writes notes"
    define :note, "a note"
    action :write, "to write a note", creates: :note, by: :writer
    scenario :share, :writer, "to share a thought", status: :in_progress do
      step :writer, :write
    end
    question "Who reads the notes?", about: :note
  RUBY

  def setup    = @dir = Dir.mktmpdir("vademecum-hook")
  def teardown = FileUtils.remove_entry(@dir)

  # One command hook for SessionStart when a session starts, resumes or is cleared; not after compaction, in the
  # middle of a task, where being told to ask about what waits would stop the agent's work.
  def test_hooks_json_runs_one_command_when_a_session_starts_and_not_after_compaction
    hooks = JSON.parse(File.read(HOOKS, encoding: Encoding::UTF_8))
    assert_equal({ "hooks" => { "SessionStart" => [{ "matcher" => "startup|resume|clear",
                                                     "hooks" => [{ "type" => "command", "command" => command,
                                                                   "timeout" => 30 }] }] } }, hooks)
    matcher = Regexp.new("\\A(?:#{hooks.dig("hooks", "SessionStart", 0, "matcher")})\\z")
    assert_equal %w[startup resume clear], %w[startup resume clear compact fork].grep(matcher)
    assert_equal %("${CLAUDE_PLUGIN_ROOT}/hooks/session-start"), command, "the plugin's own script, quoted"
    assert File.executable?(SCRIPT), "hooks/session-start runs as a command"
  end

  def test_a_project_without_a_spec_gets_nothing
    out, err, status = start(project)
    assert_equal [0, "", ""], [status.exitstatus, out, err]
  end

  # The heading, what the agent is to do, and the answer of vademecum status in the project it speaks of. The project
  # is the one Claude Code names, wherever the hook starts; run by hand, the current directory and the hook's own tool.
  def test_a_project_with_a_spec_gets_what_waits
    here = project(NOTES)
    out, err, status = start(here)
    assert_equal [0, ""], [status.exitstatus, err]
    assert_equal [HEAD, ASK, answer(here)].join("\n") + "\n", out
    assert_includes out, "#{ASK}\nOpen questions: 1. Scenarios in progress: 1. Drafts: 0.\n"
    by_hand = capture(plain, SCRIPT, unsetenv_others: true, chdir: here)
    assert_equal [out, "", 0], [*by_hand.first(2), by_hand.last.exitstatus]
  end

  # Spaces in the path of the project and in the path of the plugin change nothing.
  def test_spaces_in_the_paths
    plugin = File.join(@dir, "the plugin").tap { FileUtils.mkdir_p(it) }
    %w[bin lib hooks].each { FileUtils.cp_r(File.join(ROOT, it), plugin) }
    here = project(NOTES, "my project")
    out, err, status = start(here, root: plugin)
    assert_equal [0, "", [HEAD, ASK, answer(here)].join("\n") + "\n"], [status.exitstatus, err, out]
  end

  # Nothing waits: the heading and the tool's answer, and nothing to ask about.
  def test_nothing_waits_and_nothing_is_asked
    here = project(NOTES.sub(", status: :in_progress", "").sub(/^question .*\n/, ""))
    out, err, status = start(here)
    assert_equal [0, ""], [status.exitstatus, err]
    assert_equal [HEAD, answer(here)].join("\n") + "\n", out
    assert_includes out, "\nNothing waits: "
  end

  # An answer too long for what Claude Code shows of a hook: its first line, the numbers, and where the rest is.
  def test_a_long_answer_is_cut_down_to_its_numbers
    many = (1..80).map do
      %(question "Is note #{it} kept for the whole team, and who may still read it once its writer has left?", ) +
        "about: :note\n"
    end
    here = project(NOTES + many.join)
    assert_operator answer(here).size, :>, SHOWN
    out, err, status = start(here)
    assert_equal [0, ""], [status.exitstatus, err]
    assert_equal [HEAD, ASK, "Open questions: 81. Scenarios in progress: 1. Drafts: 0.",
                  "The whole list is too long to show here: it is in vademecum status, run in the project."]
                   .join("\n") + "\n", out
  end

  # Cut down, the answer keeps the questions assumed without the owner after its numbers, when they fit: the code
  # already does what each says. Those that do not fit leave the numbers alone, as above.
  def test_a_long_answer_keeps_what_was_assumed_without_the_owner
    many = (1..80).map do
      %(question "Is note #{it} kept for the whole team, and who may still read it once its writer has left?", ) +
        "about: :note#{%(, assumed: "yes, for as long as the team exists") if [7, 40].include?(it)}\n"
    end
    here = project(NOTES + many.join)
    whole = answer(here)
    assert_operator whole.size, :>, SHOWN
    assumed = whole.split("\n\n")[1]
    assert assumed.start_with?("Assumed without the owner (2): "), assumed
    out, err, status = start(here)
    assert_equal [0, ""], [status.exitstatus, err]
    assert_equal [HEAD, ASK, "Open questions: 81 (assumed without the owner 2). Scenarios in progress: 1. Drafts: 0.",
                  "", assumed, "",
                  "The whole list is too long to show here: it is in vademecum status, run in the project."]
                   .join("\n") + "\n", out
    assert_equal 5, assumed.lines.size

    huge = (1..80).map do
      %(question "Is note #{it} kept for the whole team, and who may still read it once its writer has left?", ) +
        %(about: :note, assumed: "yes, for as long as the team exists, and #{"then some more " * 4}"\n)
    end
    out, = start(project(NOTES + huge.join))
    assert_equal [HEAD, ASK, "Open questions: 81 (assumed without the owner 80). Scenarios in progress: 1. Drafts: 0.",
                  "The whole list is too long to show here: it is in vademecum status, run in the project."]
                   .join("\n") + "\n", out
  end

  # The group is kept up to 7,000 characters, so that with the numbers, the heading and the sentence to the agent it
  # stays within what Claude Code shows: at 7,000 it is kept, at 7,001 it is not.
  def test_the_assumed_group_is_kept_up_to_seven_thousand_characters
    plain = (1..80).map do
      %(question "Is note #{it} kept for the whole team, and who may still read it once its writer has left?", ) +
        "about: :note\n"
    end
    with = lambda do |size|
      project(NOTES + %(question "Is a note kept?", about: :note, assumed: "#{"y" * size}"\n) + plain.join)
    end
    group = ->(here) { answer(here).split("\n\n")[1] }
    size = 7000 - group.(with.(1)).size + 1
    [[size, true], [size + 1, false]].each do |chars, kept|
      here = with.(chars)
      assert_equal kept ? 7000 : 7001, group.(here).size
      out, err, status = start(here)
      assert_equal [0, ""], [status.exitstatus, err]
      assert_operator out.size, :<, SHOWN
      assert_equal kept, out.include?("\n\n#{group.(here)}\n\nThe whole list is too long"), chars
      assert_includes out, "\nOpen questions: 82 (assumed without the owner 1). Scenarios in progress: 1. Drafts: 0.\n"
    end
  end

  # A spec that does not load, or vademecum that cannot run here: the tool's own words, and the session goes on. A
  # message too long to show is cut down to what went wrong first, and where the rest is.
  def test_what_goes_wrong_is_said_and_the_session_goes_on
    here = project(%(product :notes, "a team's notes"\nrul :x, "a rule"\n))
    out, err, status = start(here)
    assert_equal [0, ""], [status.exitstatus, err]
    assert out.start_with?("#{HEAD}\n#{FAILED}\nThe spec does not load:\nmain.rb:2: there is no word rul"), out

    out, _, status = start(project(NOTES), path: [File.join(@dir, "empty").tap { FileUtils.mkdir_p(it) }])
    assert_equal 0, status.exitstatus
    assert out.start_with?("#{HEAD}\n#{FAILED}\nvademecum cannot run here"), out

    wrong = (1..200).map { %(action :write_#{it}, "to write a note", creates: :notebook, by: :writer\n) }
    out, err, status = start(project(NOTES + wrong.join))
    assert_equal [0, ""], [status.exitstatus, err]
    assert_equal [HEAD, FAILED, "The spec does not load:",
                  "main.rb:#{NOTES.lines.size + 1}: :notebook is not a place, a thing or an actor.",
                  "The rest is too long to show here: it is in vademecum check, run in the project."]
                   .join("\n") + "\n", out
  end

  private
    def command = JSON.parse(File.read(HOOKS, encoding: Encoding::UTF_8))
                      .dig("hooks", "SessionStart", 0, "hooks", 0, "command")

    # A project, with this spec in vademecum/ or without a spec.
    def project(spec = nil, name = "project")
      File.join(@dir, name).tap do |here|
        FileUtils.rm_rf(here)
        FileUtils.mkdir_p(here)
        next unless spec

        FileUtils.mkdir_p(File.join(here, "vademecum"))
        File.write(File.join(here, "vademecum", "main.rb"), spec)
      end
    end

    # What vademecum status answers in this project.
    def answer(here)
      out = StringIO.new
      Vademecum::CommandLine.run(["status"], here:, out:, err: StringIO.new)
      out.string.chomp
    end

    # The command of hooks.json, run by sh as Claude Code runs it, with the variables it sets, from another directory.
    def start(here, path: [stubs], root: ROOT)
      env = plain(path).merge("CLAUDE_PLUGIN_ROOT" => root, "CLAUDE_PROJECT_DIR" => here)
      capture(env, SH, "-c", command, unsetenv_others: true, chdir: @dir)
    end

    # A child process: [out, err, status], out and err taken as UTF-8, as vademecum writes them, whatever the locale.
    def capture(*command, **options)
      out, err, status = Open3.capture3(*command, **options)
      [out.force_encoding(Encoding::UTF_8), err.force_encoding(Encoding::UTF_8), status]
    end

    def plain(path = [stubs])
      ENV.to_h.slice("HOME", "LANG", "LC_ALL", "TMPDIR").merge("PATH" => path.join(File::PATH_SEPARATOR))
    end

    # A ruby on the path that hands over to the Ruby of this test; no mise.
    def stubs
      File.join(@dir, "stubs").tap do |dir|
        FileUtils.mkdir_p(dir)
        File.write(File.join(dir, "ruby"), %(#!/bin/sh\nexec "#{RbConfig.ruby}" "$@"\n))
        File.chmod(0o755, File.join(dir, "ruby"))
      end
    end
end
