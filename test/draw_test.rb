# frozen_string_literal: true

# The drawings: every scenario, journey, life and map of both examples comes out as a Mermaid diagram of the right
# kind, and a sentence cannot break the diagram it is written into. Whether Mermaid accepts the text is checked by
# rendering it (see docs/visualizing.md), not here.
# Run: ruby test/draw_test.rb   (TMPDIR decides where the files go)

require "minitest/autorun"
require "tmpdir"
require_relative "../lib/vademecum"

class DrawTest < Minitest::Test
  ROOT     = File.expand_path("..", __dir__)
  CAMPFIRE = Vademecum.load(File.join(ROOT, "examples", "campfire"))
  BOOKS    = [CAMPFIRE, Vademecum.load(File.join(ROOT, "examples", "accounting"))].freeze

  def test_every_scenario_is_a_sequence_and_every_journey_a_strip
    BOOKS.each do |book|
      book.names(:scenario).each { assert_match(/\AsequenceDiagram\n/, book.draw(:scenario, it), it) }
      book.names(:journey).each { assert_match(/\Aflowchart LR\n  subgraph /, book.draw(:scenario, it), it) }
    end
  end

  def test_a_scenario_names_everybody_who_takes_part
    drawn = CAMPFIRE.draw(:scenario, :ask_bot)
    %w[p_member p_bot p_campfire p_push_service].each { assert_includes drawn, " #{it} as ", it }
    assert_operator drawn.index("actor p_member"), :<, drawn.index("participant p_campfire"), "the hero stands by the system"
    assert_includes drawn, "p_member->>p_campfire: post:"
    assert_includes drawn, "Note over p_bot:"
  end

  def test_a_long_list_of_effects_is_cut_and_says_so
    note = CAMPFIRE.draw(:scenario, :ask_bot).lines.grep(/Note right of p_campfire/).first
    assert_equal Vademecum::Book::SHOWN, note.scan("•").size
    assert_match(/and \d+ more: about post/, note)
  end

  def test_the_life_of_an_entity
    drawn = BOOKS.last.draw(:states, :invoice)
    assert_match(/\AstateDiagram-v2\n/, drawn)
    assert_includes drawn, "[*] --> s_draft"
    assert_includes drawn, "s_draft --> s_issued: issue"
    assert_includes drawn, "s_issued --> s_paid: payment_reported (event)"
    refute_match(/\AstateDiagram/, CAMPFIRE.draw(:states, :room))   # no states: an answer in words, not a diagram
  end

  def test_a_move_from_any_state_is_drawn_once
    drawn = CAMPFIRE.draw(:states, :import)
    assert_includes drawn, %(state "any state" as any)
    assert_equal 1, drawn.scan("retry_import").size
    assert_includes drawn, "any --> s_pending: retry_import"
    refute_includes BOOKS.last.draw(:states, :invoice), "any state"
  end

  def test_a_state_nothing_leads_to_is_marked
    drawn = tiny(<<~SPEC).draw(:states, :order)
      product :shop, "a shop"
      actor :buyer, "somebody who buys"
      define :order, "what was bought" do
        states :open, :paid, :lost
      end
      action :pay, "to pay", changes: :order, from: :open, to: :paid, by: :buyer
    SPEC
    assert_includes drawn, "note right of s_lost: nothing leads here"
    refute_includes drawn, "note right of s_paid"
    refute_includes drawn, "note right of s_open"
  end

  # A move without from: starts where its condition says the thing is; a thing starts as what its creation says.
  def test_a_condition_on_the_state_says_where_a_move_starts
    drawn = tiny(<<~SPEC).draw(:states, :order)
      product :shop, "a shop"
      actor :buyer, "somebody who buys"
      define :order, "what was bought" do
        states :open, :paid, :returned, :gift
      end
      action :pay, "to pay", changes: :order, from: :open, to: :paid, by: :buyer
      action :send_back, "to send back", changes: :order, to: :returned, by: :buyer, if: :paid
      action :give, "to order as a gift", creates: :order, by: :buyer, if: :gift
    SPEC
    assert_includes drawn, "s_paid --> s_returned: send_back"
    assert_includes drawn, "[*] --> s_gift"
    refute_includes drawn, "any state"
    refute_includes drawn, "nothing leads here"
  end

  # A starts_as without a condition says where the life starts, in place of the first state listed.
  def test_a_starts_as_without_a_condition_is_where_the_life_starts
    drawn = tiny(<<~SPEC).draw(:states, :order)
      product :shop, "a shop"
      actor :buyer, "somebody who buys"
      define :order, "what was bought" do
        states :lost, :returned, open: "placed and not paid yet", paid: "paid"
        starts_as :open
        starts_as :paid, if: "it is bought at the counter"
      end
      action :pay, "to pay", changes: :order, from: :open, to: :paid, by: :buyer
      action :send_back, "to send back", changes: :order, from: :paid, to: :returned, by: :buyer
    SPEC
    assert_equal ["  [*] --> s_open", "  [*] --> s_paid"], drawn.lines(chomp: true).grep(/\[\*\]/)
    assert_equal ["  note right of s_lost: nothing leads here"], drawn.lines(chomp: true).grep(/note right/)
  end

  # The first state listed is a start again when an action creates the thing in it, beside the initial one.
  def test_the_first_state_listed_is_a_start_when_the_thing_is_created_in_it
    drawn = tiny(<<~SPEC).draw(:states, :order)
      product :shop, "a shop"
      actor :buyer, "somebody who buys"
      define :order, "what was bought" do
        states :lost, :returned, open: "placed and not paid yet", paid: "paid"
        starts_as :open
      end
      action :pay, "to pay", changes: :order, from: :open, to: :paid, by: :buyer
      action :send_back, "to send back", changes: :order, from: :paid, to: :returned, by: :buyer
      action :record_lost, "to record an order lost in the post", creates: :order, by: :buyer, if: :lost
    SPEC
    assert_equal ["  [*] --> s_open", "  [*] --> s_lost"], drawn.lines(chomp: true).grep(/\[\*\]/)
    refute_includes drawn, "nothing leads here"
  end

  # An effect on another thing has no from:. Its condition on that thing's state says where the move starts.
  def test_a_condition_on_another_things_state_says_where_its_move_starts
    drawn = tiny(<<~SPEC).draw(:states, :invoice)
      product :shop, "a shop"
      actor :buyer, "somebody who buys"
      define :invoice, "what the buyer owes" do
        states :draft, :issued, :void
      end
      define :order, "what was bought" do
        states :open, :paid
      end
      action :pay, "to pay", changes: :order, from: :open, to: :paid, by: :buyer do
        effect "the invoice is issued", changes: :invoice, to: :issued, if: { invoice: :draft }
        effect "a payment that comes too late voids the invoice", changes: :invoice, to: :void
      end
    SPEC
    assert_includes drawn, "s_draft --> s_issued: pay"
    assert_includes drawn, "any --> s_void: pay"
    refute_includes drawn, "any --> s_issued"
  end

  def test_the_map_puts_things_into_their_place_and_places_into_their_area
    whole = CAMPFIRE.draw(:map)
    assert_match(/subgraph a_rooms\["rooms"\]\n\s+subgraph n_room\["room"\]\n\s+n_message\["message"\]/, whole)
    assert_includes whole, %(n_membership -. "of" .-> n_user)
    rooms = CAMPFIRE.draw(:map, :rooms)
    assert_includes rooms, %(n_message["message"]), "a thing of another area that lives in a place of this one"
    refute_includes rooms, "n_query"
    assert_includes BOOKS.last.draw(:map), %(n_invoice -- "one buyer" --> n_customer)
  end

  def test_the_album_holds_every_drawing
    BOOKS.each do |book|
      album = book.draw
      living = book.lines(:actor, :place, :define).count { |line| book.locals.any? { it.owner == line.name && it.sort == :state } }
      assert_equal 1 + living + book.names(:scenario, :journey).size, album.scan("```mermaid").size
      book.lines(:action).each { assert_includes album, "| `#{it.name}` |" }
    end
  end

  def test_who_may_do_what
    row = CAMPFIRE.draw.lines.grep(/\| `create_room` \|/).first
    head = CAMPFIRE.draw.lines.grep(/\A\| area \| action \|/).first.split("|").map(&:strip)
    cells = head.zip(row.split("|").map(&:strip)).to_h
    assert_equal %w[if yes], cells.values_at("member", "administrator")
    assert_equal ["", ""], cells.values_at("guest", "bot")
  end

  def test_a_sentence_cannot_break_a_diagram
    drawn = tiny(<<~SPEC).draw(:scenario, :checkout)
      product :shop, "a shop"
      actor :buyer, "somebody who buys"
      define :order, "what was bought"
      action :pay, %(to pay; with a "card" or #cash), changes: :order, by: :buyer do
        effect %(the order is "paid"; a receipt #1 follows)
      end
      scenario :checkout, :buyer, "to get what they chose" do
        step :buyer, :pay, "types; clicks"
      end
    SPEC
    refute_match(/[;"]/, drawn.gsub(/#(35|59|quot);/, ""))
    assert_includes drawn, "#quot;card#quot;"
    assert_includes drawn, "#35;cash"
  end

  def test_a_name_the_spec_does_not_know
    assert_raises(Vademecum::Unknown) { CAMPFIRE.draw(:scenario, :no_such) }
    assert_raises(Vademecum::Unknown) { CAMPFIRE.draw(:map, :message) }   # a map is of the product, an area or a place
  end

  private
    def tiny(source)
      Dir.mktmpdir("vademecum-draw") do |dir|
        File.write(File.join(dir, "main.rb"), source)
        Vademecum.load(dir)
      end
    end
end
