# frozen_string_literal: true

# Where a statement stands: its file below the directory of the spec, and the lines it takes there. data prints
# them; the specs here are invented.
# Run: ruby test/positions_test.rb

require "minitest/autorun"
require "fileutils"
require "tmpdir"
require_relative "../lib/vademecum"

class PositionsTest < Minitest::Test
  EXAMPLES = File.expand_path("../examples", __dir__)

  # The start of every spec below: nine lines, so what a test adds begins at line 10.
  START = <<~'SPEC'
    product :library, "a library that lends books"

    actor :reader, "somebody who borrows books"
    place :shelf, "where the books stand" do
      accessed_by :reader
    end
    define :book, "a book of the library", in: :shelf do
      states :free, :lent
    end
  SPEC

  def test_every_statement_of_the_examples_ends_where_it_starts_or_later
    %w[campfire accounting].each do |name|
      said = Vademecum.load(File.join(EXAMPLES, name)).said
      assert_empty said.reject { it.last_line.is_a?(Integer) && it.line <= it.last_line }, name
      assert said.any? { it.last_line > it.line }, name
    end
  end

  def test_a_statement_ends_with_its_block_and_a_nested_one_has_lines_of_its_own
    said = spec(<<~'SPEC')
      action :borrow, "takes a book home",
             changes: :book, by: :reader do
        effect "the librarian is told",
               only: :lent,
               because: "rare books are watched"
        effect "the shelf shows a gap"
      end
      limit :books, "books at one reader", 5, :requests
    SPEC
    assert_equal [[:product, 1, 1], [:actor, 3, 3], [:place, 4, 6], [:accessed_by, 5, 5], [:define, 7, 9],
                  [:states, 8, 8], [:action, 10, 16], [:effect, 12, 14], [:effect, 15, 15], [:limit, 17, 17]],
                 said.map { [it.word, it.line, it.last_line] }
  end

  # Work is counted, not timed: the calls that loading makes. Twice the statements, each with two heredocs, take about
  # twice the calls; looking through every heredoc for every statement would take nearly four times.
  def test_the_work_of_loading_grows_with_the_spec_and_not_with_its_square
    spec("")   # so that what Ruby loads the first time is not counted
    few, many = [150, 300].map do |size|
      things = Array.new(size) do |i|
        "define :thing#{i}, <<~ONE.strip, because: <<~TWO.strip\n  a thing\nONE\n  why it is there\nTWO\n"
      end
      calls = 0
      TracePoint.new(:call, :c_call, :b_call) { calls += 1 }.enable { spec(things.join) }
      calls
    end
    assert_operator many, :<, few * 2.5
  end

  def test_the_same_word_twice_on_one_line_keeps_each_its_own_last_line
    assert_equal [[11, 11], [11, 12], [12, 12]], effects(<<~'SPEC')
      action :borrow, "takes a book home", changes: :book, by: :reader do
        effect "one"; effect "two",
          because: "it is so"; effect "three"
      end
    SPEC
  end

  def test_the_statements_of_a_loop_share_the_lines_of_the_one_that_says_them
    assert_equal [[12, 13], [12, 13], [14, 14]], effects(<<~'SPEC')
      action :borrow, "takes a book home", changes: :book, by: :reader do
        %w[one two].each do |text|
          effect text,
                 because: "it is so"
        end; effect "three"
      end
    SPEC
  end

  def test_a_sentence_in_a_heredoc_belongs_to_its_statement
    assert_equal [[11, 14], [15, 15]], effects(<<~'SPEC')
      action :borrow, "takes a book home", changes: :book, by: :reader do
        effect <<~TEXT.strip, because: "it is so"
          the librarian
          is told
        TEXT
        effect "two"
      end
    SPEC
  end

  # Said through a method object, the word stands nowhere in the file as a call of its own.
  def test_a_statement_that_is_not_found_in_the_file_ends_where_it_starts
    assert_equal [[11, 11]], effects(<<~'SPEC')
      action :borrow, "takes a book home", changes: :book, by: :reader do
        method(:effect).call("one",
                             because: "it is so")
      end
    SPEC
  end

  def test_a_statement_that_is_not_found_takes_the_lines_of_the_same_word_on_its_line
    assert_equal [[11, 12], [11, 12]], effects(<<~'SPEC')
      action :borrow, "takes a book home", changes: :book, by: :reader do
        method(:effect).call("one"); effect "two",
                                            because: "it is so"
      end
    SPEC
  end

  def test_two_files_of_one_name_are_told_apart_by_their_path_below_the_spec
    Dir.mktmpdir("vademecum-positions") do |dir|
      %w[sub other].each { FileUtils.mkdir(File.join(dir, it)) }
      File.write(File.join(dir, "main.rb"), START)
      File.write(File.join(dir, "sub", "same.rb"), %(rule :quiet, "nobody shouts"\n))
      File.write(File.join(dir, "other", "same.rb"), %(rule :clean, "nobody eats"\n))
      book = Vademecum.load(File.join(dir, ""))
      assert_equal({ library: "main.rb", quiet: "sub/same.rb", clean: "other/same.rb" },
                   %i[library quiet clean].to_h { [it, book.intro(it).below] })
      assert_equal %w[sub/same.rb:1 other/same.rb:1], %i[quiet clean].map { book.intro(it).at }

      alone = Vademecum.load(File.join(dir, "main.rb"))   # a spec of one file: below the directory it stands in
      assert_equal "main.rb", alone.intro(:library).below
    end
  end

  # Two files of one name in different directories: every answer and every error says which of them it means, by the
  # path below the directory of the spec. A spec whose files all stand at its top reads as it always did.
  def test_a_position_says_which_of_two_files_of_one_name_it_means
    files = { "main.rb" => START, "a/s.rb" => %(area :lending, "lending"\naction :lend, "to lend", changes: :book, ) +
                                              %(from: :free, to: :lent, by: :reader\nquestion "For how long?", about: :lend\n),
              "b/s.rb" => %(area :returns, "returns"\naction :return, "to bring back", changes: :book, ) +
                          %(from: :lent, to: :free, by: :reader\nquestion "Is there a fine?", about: :return\n) }
    in_files(files) do |dir|
      book = Vademecum.load(dir)
      [book.about(:lend), book.who(:lend), book.cases(:lend), book.status, book.gaps_report].each do
        assert_includes it, "a/s.rb:"
        refute_match(%r{(?<!a/|b/)\bs\.rb}, it)
      end
      assert_includes book.about(:lend), 'question "For how long?", about: :lend   (a/s.rb:3)'
      assert_includes book.about(:library), ":returns — returns (b/s.rb: actions 1, scenarios 0, questions 1)"
      assert_match(%r{\Aword +main a/s b/s total$}, book.stats.lines.first.chomp)
    end
    # Said as a file is read, and once all are in; the second place in the same message too.
    { %(rule "x", "a rule") => 'b/s.rb:4: rule: the name is a symbol (:name)', "limit :x" => "b/s.rb:4: a name, a sentence",
      %(rule :x, "a" + 5) => "b/s.rb:4: no implicit conversion", %(rule :x, raise("no")) => "b/s.rb:4: this line cannot be read",
      %(define :lend, "a loan") => "b/s.rb:4: :lend was already introduced at a/s.rb:2",
      %(rule :x, "x", about: :nope) => "b/s.rb:4: :nope is not a name" }.each do |line, said|
      in_files(files.merge("b/s.rb" => files.fetch("b/s.rb") + line)) do |dir|
        assert_includes assert_raises(Vademecum::Error, line) { Vademecum.load(dir) }.message, said
      end
    end
  end


  private
    # Yields a directory with these files, by their paths below it.
    def in_files(files)
      Dir.mktmpdir("vademecum-positions") do |dir|
        files.each do |path, text|
          FileUtils.mkdir_p(File.dirname(File.join(dir, path)))
          File.write(File.join(dir, path), text)
        end
        yield dir
      end
    end

    def spec(more)
      Dir.mktmpdir("vademecum-positions") do |dir|
        File.write(File.join(dir, "main.rb"), START + more)
        Vademecum.load(dir).said
      end
    end

    def effects(more) = spec(more).select { it.word == :effect }.map { [it.line, it.last_line] }
end
