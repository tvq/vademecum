# frozen_string_literal: true

# Every kind of gap on a small spec, three ways: the tool finds it; a sentence closes it; a question about its name
# marks it asked. A gap is not an error: every variant loads.
# Run: ruby test/gaps_test.rb   (TMPDIR decides where the files go)

require "minitest/autorun"
require "tmpdir"
require_relative "../lib/vademecum"

class GapsTest < Minitest::Test
  BASE = <<~RUBY
    product :notes, "a team's notes"
    actor :writer, "somebody who writes notes"
    define :note, "a note", of: :writer do
      states draft: "a draft", published: "published"
      # note
    end
    action :write, "to write a note", creates: :note, by: :writer
    action :publish, "to publish a note", changes: :note, from: :draft, to: :published, by: :writer
    scenario :share, :writer, "to share a thought" do
      step :writer, :write
      step :writer, :publish
    end
  RUBY

  BOARD = <<~RUBY
    place :board, "a board" do
      accessed_by :writer, through: :seat
    end
    define :seat, "a seat at the board", in: :board, of: :writer
    action :open_board, "to set up a board", creates: :board, by: :writer do
      effect "whoever sets up the board gets a seat", creates: :seat
    end
    scenario :gather, :writer, "to gather the team" do
      step :writer, :open_board
    end
  RUBY
  LEAVE = <<~RUBY
    action :leave, "to leave the board", deletes: :seat, by: :writer, if: :own
    scenario :go, :writer, "to leave the board" do
      step :writer, :leave
    end
  RUBY
  OPEN = <<~RUBY
    place :board, "a board" do
      accessed_by :writer
    end
    action :open_board, "to set up a board", creates: :board, by: :writer
    scenario :gather, :writer, "to gather the team" do
      step :writer, :open_board
    end
  RUBY
  COMMENTS = <<~RUBY
    define :comment, "a comment on a note", in: :note
    action :add_comment, "to comment on a note", creates: :comment, by: :writer
    scenario :discuss, :writer, "to discuss a note" do
      step :writer, :add_comment
      step :writer, :delete_note
    end
  RUBY
  DELETE = %(action :delete_note, "to delete a note", deletes: :note, by: :writer\n)
  DELETE_SAID = <<~RUBY
    action :delete_note, "to delete a note", deletes: :note, by: :writer do
      effect "its comments disappear together with it", deletes: :comment
    end
  RUBY
  TOPIC = <<~RUBY
    action :add_topic, "to add a topic", creates: :topic, by: :writer
    scenario :organize, :writer, "to put the notes in order" do
      step :writer, :add_topic
    end
  RUBY
  ARCHIVED = ['published: "published"', 'published: "published", archived: "in the archive"'].freeze
  ARCHIVE = <<~RUBY
    action :archive, "to put a note in the archive", changes: :note, from: :published, to: :archived, by: :writer
    scenario :tidy, :writer, "to tidy up" do
      step :writer, :archive
    end
  RUBY
  READ = %(action :read, "to read a note", reads: :note, by: :writer\n)
  FILE = <<~RUBY
    action :file, "to file an old note straight into the archive", creates: :note, by: :writer, if: :archived
    scenario :keep, :writer, "to keep an old note" do
      step :writer, :file
    end
  RUBY

  # kind => [name of the gap, found, closed, asked]; each variant is [lines in the note's block, lines after, change]
  KINDS = {
    uncreated: [:tag, ["", %(define :tag, "a label"\n)],
                ["", %(define :tag, "a label"\naction :add_tag, "to add a label", creates: :tag, by: :writer\n) +
                     %(scenario :label, :writer, "to label a note" do\n  step :writer, :add_tag\nend\n)],
                ["", %(define :tag, "a label"\nquestion "Where do labels come from?", about: :tag\n)]],
    no_leaving: [:seat, ["", BOARD], ["", BOARD + LEAVE],
                 ["", BOARD + %(question "How does one leave the board?", about: :seat\n)]],
    open_door: [:board, ["", OPEN], ["", BOARD + LEAVE],
                ["", OPEN + %(question "Who belongs to the board?", about: :board\n)]],
    orphans: [:delete_note, ["", COMMENTS + DELETE], ["", COMMENTS + DELETE_SAID],
              ["", COMMENTS + DELETE +
                   %(question "What happens to the comments of a deleted note?", about: :delete_note\n)]],
    one_sided: [:topic, [%(  one :subject, "the topic of a note", is: :topic\n), %(define :topic, "a topic"\n) + TOPIC],
                [%(  one :subject, "the topic of a note", is: :topic\n),
                 %(define :topic, "a topic" do\n  many :entries, "the notes on this topic", is: :note\nend\n) + TOPIC],
                [%(  one :subject, "the topic of a note", is: :topic\n),
                 %(define :topic, "a topic"\n) + TOPIC +
                   %(question "How many notes does one topic have?", about: :topic\n)]],
    unreachable: [:archived, ["", "", ARCHIVED], ["", ARCHIVE, ARCHIVED],
                  ["", %(question "How does a note get to the archive?", about: :archived\n), ARCHIVED]],
    unnamed: [:short, ["  kinds :short, :long\n", ""], [%(  kinds short: "short", long: "long"\n), ""],
              ["  kinds :short, :long\n", %(question "How do short notes differ from long ones?", about: :short\n)]],
    no_scenario: [:read, ["", READ],
                  ["", READ + %(scenario :look, :writer, "to take a look" do\n  step :writer, :read\nend\n)],
                  ["", READ + %(question "Who reads other people's notes?", about: :read\n)]]
  }.freeze

  def test_the_base_has_no_gaps
    assert_empty book(["", ""]).gaps
  end

  def test_every_kind_is_named_in_the_report
    assert_equal Vademecum::GAPS.keys.sort, KINDS.keys.sort
  end

  def test_each_gap_is_found
    KINDS.each do |kind, (name, found, _, _)|
      gaps = book(found).gaps
      assert gaps.any? { it.kind == kind && it.name == name }, "#{kind}: no gap :#{name}"
      assert_equal [kind], gaps.map(&:kind).uniq, "#{kind}: only this kind of gap"
      assert gaps.none? { book(found).asked(it).any? }, "#{kind}: nobody has asked yet"
    end
  end

  def test_a_sentence_closes_each_gap
    KINDS.each { |kind, (_, _, closed, _)| assert_empty book(closed).gaps, kind }
  end

  # With creates:, if: says what the new thing is; a state a thing is created in is reached.
  def test_a_state_given_at_creation_is_reached
    assert_empty book(["", FILE, ARCHIVED]).gaps
  end

  # A starts_as without a condition names the initial state. The first one listed is then a state like any other:
  # something has to lead to it. With a condition a starts_as adds a start and takes none away.
  def test_the_first_state_is_not_reached_from_the_start_when_another_is_the_initial_one
    ["", ", if: []", ", unless: []", %(, because: "notes are copied from a leaflet")].each do |no_condition|
      found = book(["  starts_as :published#{no_condition}\n", ""]).gaps
      assert_equal [%i[unreachable draft]], found.map { [it.kind, it.name] }, no_condition
      assert_includes found.first.detail, "no action, event or effect has to: :draft (a state of :note)"
    end

    tone = %(  states :tone, "how it sounds", plain: "plain", warm: "warm"\n)
    ["  starts_as :draft\n", %(  starts_as :published, if: "it is copied from a printed leaflet"\n),
     %(  starts_as :published, unless: "it is written here"\n), "#{tone}  starts_as :warm\n"].each do |quiet|
      assert_empty book([quiet, ""]).gaps, quiet
    end

    back = %(action :withdraw, "to take a note back", changes: :note, from: :published, to: :draft, by: :writer\n) +
           %(scenario :rethink, :writer, "to think again" do\n  step :writer, :withdraw\nend\n)
    assert_empty book(["  starts_as :published\n", back]).gaps

    # Each entity has its own initial state, also where another one has states of the same names.
    reply = %(define :reply, "an answer to a note" do\n  states draft: "not sent yet", published: "sent"\n) +
            %(  starts_as :draft\nend\n)
    found = book(["  starts_as :published\n", reply]).gaps.select { it.kind == :unreachable }
    assert_equal [[:draft, "no action, event or effect has to: :draft (a state of :note)"],
                  [:published, "no action, event or effect has to: :published (a state of :reply)"]],
                 found.map { [it.name, it.detail] }
  end

  # A one says there is exactly one (with optional: true, one or none): deleting what it points at leaves the holder
  # without it. A many says any number, also none: deleting one of them leaves the holder as it was.
  def test_only_a_one_makes_a_dependent
    drop = <<~RUBY
      action :delete_note, "to delete a note", deletes: :note, by: :writer
      action :drop_topic, "to drop a topic", deletes: :topic, by: :writer
      scenario :clear, :writer, "to clear away" do
        step :writer, :delete_note
        step :writer, :drop_topic
      end
    RUBY
    [%(many :entries, "the notes on this topic", is: :note), "many :note"].each do |many|
      topic = %(define :topic, "a topic" do\n  #{many}\nend\n) + TOPIC + drop
      ["", ", optional: true"].each do |optional|
        found = book([%(  one :subject, "the topic of a note", is: :topic#{optional}\n), topic]).gaps
        assert_equal [[:orphans, :drop_topic, ":drop_topic deletes :topic, and no effect says what happens to :note"]],
                     found.map { [it.kind, it.name, it.detail] }, "#{many}#{optional}"
      end
    end
  end

  def test_a_question_marks_each_gap_asked
    KINDS.each do |kind, (name, _, _, asked)|
      spec = book(asked)
      gap = spec.gaps.find { it.kind == kind && it.name == name }
      refute_nil gap, kind
      assert_equal 1, spec.asked(gap).size, kind
      assert_includes spec.gaps_report, "question about this name: #{spec.asked(gap).first.text}", kind
      assert_includes spec.summary, "a question about the same name stands next to 1 of them", kind
    end
  end

  private
    def book((note, after, change))
      source = BASE.sub("  # note\n", note) + after
      source = source.sub(*change) if change
      Dir.mktmpdir("vademecum-gaps") do |dir|
        File.write(File.join(dir, "spec.rb"), source)
        Vademecum.load(dir)
      end
    end
end
