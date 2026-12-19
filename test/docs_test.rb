# frozen_string_literal: true

# The spec code the guides and the README show. Every fenced ruby block in docs/starting.md that is a whole spec (its
# first statement is product) loads on its own and holds together; every fenced ruby block in docs/building.md is a new
# feature for the choir of starting.md and loads on top of its second spec; the one ruby block of README.md, the same
# choir when it is handed to a builder, loads when saved alone, as the README says. So no guide shows code the tool
# would refuse. And the README prints what the tool answers on that block today: every answer after "$ vademecum …",
# its exit code after "$ echo $?", and its drawing; the statements its transcript shows are those of the block.
# Run: ruby test/docs_test.rb   (TMPDIR decides where the copies go)

require "minitest/autorun"
require "stringio"
require "tmpdir"
require_relative "../lib/vademecum"
require_relative "../lib/vademecum/command_line"

class DocsTest < Minitest::Test
  STARTING = File.expand_path("../docs/starting.md", __dir__)
  BUILDING = File.expand_path("../docs/building.md", __dir__)
  README   = File.expand_path("../README.md", __dir__)
  Fence    = Data.define(:info, :body, :above)   # a fenced block: what follows its backticks, its text, the line above

  def test_starting_shows_the_spec_before_and_after_the_first_slice
    assert_path_exists STARTING
    assert_operator specs.size, :>=, 2, "the worked example: a whole spec after the first conversation and after " \
                                        "the first slice"
  end

  def test_every_whole_spec_in_starting_loads
    specs.each.with_index(1) do |source, number|
      assert_loads({ "main.rb" => source }, "whole spec #{number} in docs/starting.md")
    end
  end

  def test_every_feature_in_building_loads_on_top_of_the_choir
    assert_operator features.size, :>=, 1, "the example of a new feature in docs/building.md"
    features.each.with_index(1) do |source, number|
      assert_loads({ "main.rb" => specs.fetch(1), "feature.rb" => source },
                   "example #{number} in docs/building.md, on top of the second whole spec of docs/starting.md")
    end
  end

  def test_the_spec_in_the_readme_loads_on_its_own
    readme = blocks(README)
    assert_equal 1, readme.size, "the spec of the choir in README.md"
    assert_loads({ "main.rb" => readme.first }, "the spec in README.md")
  end

  # In every fenced block, a line "$ vademecum ARGS" is followed by what the command line answers on the README's spec,
  # saved as vademecum/main.rb, up to the next "$ " line or the end of the block; "$ echo $?" by the exit code of the
  # command just before it. Every line of the file that starts with "$ vademecum ", indented or not, is replayed so, and
  # there are at least three. Any other "$ " command in a fence fails on purpose, and so does a fenced line that starts
  # with "vademecum " without "$ ". A Mermaid block stands under a comment that names the command that draws it.
  def test_the_readme_prints_what_the_tool_answers_on_its_spec
    fences   = fenced(README)
    commands = File.readlines(README, encoding: Encoding::UTF_8).count { it.lstrip.start_with?("$ vademecum ") }
    replayed = 0
    fences.each do |fence|
      bare = fence.body.lines.find { it.lstrip.start_with?("vademecum ") }
      refute bare, "README.md: #{bare&.strip} stands in a fence without \"$ \", so it is not replayed"
    end
    in_project(blocks(README).fetch(0)) do |here|
      fences.each do |fence|
        before = nil   # [the command just before, its exit code], until a "$ echo $?" uses it up
        fence.body.split(/^(?=\$ )/).grep(/\A\$ /).each do |part|
          command, printed = part.split("\n", 2).then { |first, rest| [first, shown(rest.to_s)] }
          case command.split
          in ["$", "echo", "$?"]
            refute_nil before, "README.md: #{command} with no vademecum command just before it in its block"
            assert_equal before.last, Integer(printed, exception: false), "README.md: the exit code of #{before.first}"
            before = nil
          in ["$", "vademecum", *args]
            code, answer = ask(args, here)
            assert_equal shown(answer), printed, "README.md: #{command}"
            before = [command, code]
            replayed += 1
          else
            flunk "README.md: #{command}: only $ vademecum … and $ echo $? are replayed"
          end
        end
      end
      fences.select { it.info == "mermaid" }.each do |fence|
        args = fence.above[/\A<!-- vademecum (.+) -->\z/, 1]
        refute_nil args, "README.md: a Mermaid block stands under a comment such as <!-- vademecum draw … -->"
        assert_equal shown(ask(args.split, here).last), shown(fence.body),
                     "README.md: the Mermaid block of vademecum #{args}"
      end
    end
    assert_operator commands, :>=, 3, "README.md: the lines that start with \"$ vademecum \""
    assert_equal commands, replayed, "README.md: the lines that start with \"$ vademecum \", against those replayed"
  end

  # The statements the transcript of README.md shows under the answers are the spec's own: each one, its lines joined,
  # stands in the ruby block, where the scenario is in progress. In the transcript the first statement with a mark is
  # the scenario, written with status: :draft; the only one after it is the line status: :in_progress, which is not
  # compared.
  def test_the_transcript_shows_the_statements_of_the_spec
    spec    = squeezed(blocks(README).fetch(0))
    written = fenced(README).select { it.info == "text" }.flat_map { statements(it.body) }
    refute_empty written, "README.md: the statements in the transcript"
    marks = written.grep(/status:/)
    assert_match(/\Ascenario .*status: :draft\z/, marks.first.to_s,
                 "README.md: the first mark in the transcript is the scenario, written with status: :draft")
    assert_equal ["status: :in_progress"], marks.drop(1),
                 "README.md: after the draft, the transcript marks the scenario on a line of its own"
    written.reject { it.start_with?("status:") }.map { it.sub("status: :draft", "status: :in_progress") }.each do
      assert spec.include?(it), "README.md: the transcript shows a statement the spec block does not have: #{it}"
    end
  end

  private
    def blocks(guide) = fenced(guide).select { it.info == "ruby" }.map(&:body)
    def specs         = blocks(STARTING).select { whole?(it) }
    def features      = blocks(BUILDING).reject { whole?(it) }
    def shown(text)   = text.sub(/\n+\z/, "")   # without the blank lines at its end
    def squeezed(text) = text.split.join(" ")   # lines joined, every run of spaces one

    def whole?(block) = block.lines.map(&:strip).reject { it.empty? || it.start_with?("#") }.first.to_s
                             .start_with?("product ")

    # The fenced blocks of a Markdown file, paired line by line: a line that starts with three backticks opens a block,
    # whatever follows them, and the next such line closes it.
    def fenced(file)
      lines = File.readlines(file, chomp: true, encoding: Encoding::UTF_8)
      marks = lines.each_index.select { lines[it].start_with?("```") }
      assert marks.size.even?, "#{File.basename(file)}: a fence that is never closed"
      marks.each_slice(2).map do |from, to|
        Fence.new(lines[from].delete_prefix("```").strip, lines[from + 1...to].map { "#{it}\n" }.join,
                  from.positive? ? lines[from - 1] : "")
      end
    end

    # The statements in a transcript: a line indented by twelve spaces starts one, and a line indented further right
    # under it goes on with it. Any other line indented beyond the eight spaces of speech fails, so that no statement
    # goes unchecked.
    def statements(text)
      runs  = text.lines.chunk_while { |line, below| line.match?(/\A {12}/) && below.match?(/\A {13}/) }.to_a
      stray = runs.map(&:first).find { it.match?(/\A {9}/) && !it.match?(/\A {12}\S/) }
      refute stray, "README.md: a line of the transcript indented neither as speech nor as a statement: #{stray&.strip}"
      runs.select { it.first.match?(/\A {12}\S/) }.map { squeezed(it.join) }
    end

    def assert_loads(files, what)
      Dir.mktmpdir("vademecum-docs") do |dir|
        files.each { |name, source| File.write(File.join(dir, name), source) }
        assert_kind_of Vademecum::Book, Vademecum.load(dir)
      rescue Vademecum::Error => error
        flunk "#{what}: #{error.message}"
      end
    end

    # A scratch project with this spec in vademecum/main.rb.
    def in_project(spec)
      Dir.mktmpdir("vademecum-readme") do |here|
        Dir.mkdir(File.join(here, "vademecum"))
        File.write(File.join(here, "vademecum", "main.rb"), spec)
        yield here
      end
    end

    # The command line in this process, as if started in the directory here: [exit code, what a terminal shows].
    def ask(args, here)
      out = StringIO.new
      [Vademecum::CommandLine.run(args, here:, out:, err: out), out.string]
    end
end
