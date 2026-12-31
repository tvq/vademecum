# frozen_string_literal: true

# The sketches: the drawings as plain text, for a terminal. Each kind on a small spec, letter for letter; every line
# of both examples fits 100 characters, ends with no space and comes out the same twice; and a sketch shows as many
# steps, moves, starts, places and ties as the drawing of the same kind, because both are worked out by the same
# methods. The guide's sample is what the tool prints.
# Run: ruby test/sketch_test.rb   (TMPDIR decides where the files go)

require "minitest/autorun"
require "tmpdir"
require_relative "../lib/vademecum"

class SketchTest < Minitest::Test
  ROOT  = File.expand_path("..", __dir__)
  BOOKS = %w[campfire accounting].to_h { [it, Vademecum.load(File.join(ROOT, "examples", it))] }.freeze
  SHOP  = <<~SPEC
    product :shop, "a shop"
    actor    :buyer,  "somebody who buys"
    actor    :seller, "somebody who sells" do
      role :clerk, "a seller at the counter"
    end
    external :bank,   "the buyer's bank"
    place :store, "a store" do
      accessed_by :seller
    end
    define :order, "what was bought", in: :store, of: :buyer do
      one    :basket
      states :open, :paid, :sent, :lost
    end
    define :basket, "what the buyer chose", in: :store
    action :buy,    "to place an order", creates: :order, by: :buyer
    action :pay,    "to pay for an order", changes: :order, from: :open, to: :paid, by: :buyer, via: :bank do
      effect "the seller is told"
      effect "the bank sends a receipt", via: :bank
    end
    action :send,   "to send an order", changes: :order, from: :paid, to: :sent, by: :clerk
    action :refund, "to give the money back", changes: :order, from: :paid, to: :open, by: :clerk
    event  :payment_reported, "the bank reported the payment", changes: :order, from: :open, to: :paid, via: :bank
    scenario :checkout, :buyer, "to get what they chose" do
      step :buyer, :buy
      step :buyer, :pay, "with a card"
      step :clerk, "wraps the parcel"
      step :clerk, :send
    end
    scenario :gift, :buyer, "to send a present", status: :draft do
      step :buyer, :buy
    end
    scenario :exchange, :buyer, "to swap what they got", status: :in_progress do
      step :clerk, :refund
    end
    journey :shopping, :buyer, "to shop", through: [:checkout, :gift]
  SPEC
  # An area with a place that its own actor is let into without a thing of their own, and an area with no entity.
  CARE = <<~SPEC
    area :care, "after the sale"
    place :desk, "the desk where complaints are taken" do
      accessed_by :seller
    end
    define :complaint, "what a buyer is unhappy about", in: :desk, of: :buyer
    action :complain, "to take a complaint", creates: :complaint, by: :seller
  SPEC
  PROMOTION = <<~SPEC
    area :promotion, "telling people about the shop"
    action :advertise, "to advertise the shop", reads: :basket, by: :clerk
  SPEC

  def setup = @shop = tiny("main.rb" => SHOP)

  # The hero first; a step that changes a state says how; a call, an effect, a step outside the system.
  def test_a_scenario_with_two_actors_a_call_an_effect_and_a_step_outside_the_system
    assert_equal <<~TEXT.chomp, @shop.sketch(:scenario, :checkout)
      checkout: as buyer I want to get what they chose
         buyer     clerk     shop → bank
      1. buy: to place an order
      2. pay (order: open → paid): to pay for an order — with a card
                             → bank
                             → bank: the bank sends a receipt
                             • the seller is told
      3.           outside the system — wraps the parcel
      4.           send (order: paid → sent): to send an order
      The conditions of each step and what stands along the way: vademecum scenario checkout
    TEXT
  end

  # With nothing under the system, the system is not named.
  def test_a_scenario_that_the_system_does_not_do_yet_shows_its_mark
    assert_equal <<~TEXT.chomp, @shop.sketch(:scenario, :gift)
      gift (status: :draft): as buyer I want to send a present
         buyer
      1. buy: to place an order
      The conditions of each step and what stands along the way: vademecum scenario gift
    TEXT
    assert_equal ["exchange (status: :in_progress): as buyer I want to swap what they got", "   buyer     clerk"],
                 @shop.sketch(:scenario, :exchange).lines(chomp: true).first(2)
  end

  def test_a_journey
    assert_equal <<~TEXT.chomp, @shop.sketch(:scenario, :shopping)
      shopping: as buyer I want to shop
      1. checkout: to get what they chose
         buyer  to place an order
         buyer  to pay for an order
         clerk  outside the system — wraps the parcel
         clerk  to send an order
      2. gift (status: :draft): to send a present
         buyer  to place an order
    TEXT
  end

  def test_states_with_a_branch_an_event_and_a_state_nothing_leads_to
    assert_equal <<~TEXT.chomp, @shop.sketch(:states, :order)
      order: ──▶ open ──pay──▶ paid ──send──▶ sent
                               paid ──refund──▶ open ──payment_reported (event)──▶ paid
                 lost — nothing leads here
    TEXT
    assert_equal @shop.draw(:states, :basket), @shop.sketch(:states, :basket), "no states: the same words"
  end

  # A move from any state is said once, from "any state"; a step whose action moves from any state says so too.
  def test_moves_from_any_state_and_a_second_start
    book = tiny("main.rb" => <<~SPEC)
      product :shop, "a shop"
      actor :buyer, "somebody who buys"
      define :order, "what was bought" do
        states :open, :paid, :gift
      end
      action :pay, "to pay", changes: :order, from: :open, to: :paid, by: :buyer
      action :give, "to order as a gift", creates: :order, by: :buyer, if: :gift
      action :reopen, "to open it again", changes: :order, to: :open, by: :buyer
      scenario :again, :buyer, "to change their mind" do
        step :buyer, :reopen
      end
    SPEC
    assert_equal <<~TEXT.chomp, book.sketch(:states, :order)
      order: ──▶ open ──pay──▶ paid
             ──▶ gift
                 any state ──reopen──▶ open
    TEXT
    assert_equal "1. reopen (order: any state → open): to open it again", book.sketch(:scenario, :again).lines[2].chomp
  end

  def test_a_map
    book = tiny("main.rb" => SHOP, "care.rb" => CARE, "promotion.rb" => PROMOTION)
    assert_equal <<~TEXT.chomp, book.sketch(:map)
      buyer (actor)
      seller (actor) as clerk
        ┄┄belongs┄┄▶ store
        ┄┄belongs┄┄▶ desk
      store (place)
      order — in store, of buyer
        ──one──▶ basket
      basket — in store
      care (area)
        desk (place)
        complaint — in desk, of buyer
    TEXT
  end

  # A tie that leaves an entity the map does not draw stands last, with the name it leaves; an area where nothing
  # lives says so.
  def test_ties_from_entities_not_drawn_and_an_empty_map
    book = tiny("main.rb" => SHOP, "care.rb" => CARE, "promotion.rb" => PROMOTION)
    assert_equal <<~TEXT.chomp, book.sketch(:map, :care)
      buyer (actor)
      care (area)
        desk (place)
        complaint — in desk, of buyer
      seller ┄┄belongs┄┄▶ desk
    TEXT
    assert_equal "not stated: nothing lives in :promotion", book.sketch(:map, :promotion)
    empty = tiny("main.rb" => %(product :shop, "a shop"\n))
    assert_equal "not stated: nothing lives in :shop", empty.sketch(:map)
    assert_includes empty.sketch, "\nnot stated: the spec has no action\n"
  end

  # What does not fit beside a name goes on deeper than the names and the ties, so that it is not read as one.
  def test_marks_that_do_not_fit_go_on_below
    lets   = " do\n  accessed_by :buyer\nend"
    room   = "a_room_with_a_long_name"
    buyers = (1..4).map { "a_buyer_with_a_long_name_#{it}" }
    book   = tiny("main.rb" => <<~SPEC)
      product :shop, "a shop"
      actor :buyer, "somebody who buys"
      #{buyers.map { "actor :#{it}, \"somebody who buys\"" }.join("\n")}
      place :shelf, "a shelf", in: :#{room}#{lets}
      place :#{room}, "a room"#{lets}
      define :jar, "a jar", in: :#{room}, of: %i[#{buyers.join(" ")}]
    SPEC
    rows = book.sketch(:map).lines(chomp: true)
    assert_includes rows, "shelf (place) — in a_room_with_a_long_name"
    assert_equal ["jar — in a_room_with_a_long_name, of a_buyer_with_a_long_name_1, of a_buyer_with_a_long_name_2,",
                  "    of a_buyer_with_a_long_name_3, of a_buyer_with_a_long_name_4"], rows.last(2)
  end

  # A row ends between two marks, never inside one, unless that one alone is longer than a row.
  def test_a_mark_is_split_only_when_no_row_holds_it
    long = ["a"] * 50 * " "   # 99 characters
    book = tiny("main.rb" => <<~SPEC)
      product :shop, "a shop"
      actor :"buyer of the whole shop", "somebody who buys"
      actor :"#{long[0, 91]}", "an actor with a name that just fits"
      define :box, "a box"
      define :"#{long}", "a thing with a long name"
      define :jar, "a jar", in: :box, of: [:"#{long[0, 91]}", :"buyer of the whole shop"]
      define :lid, "a lid", in: :"#{long}", of: :"buyer of the whole shop"
    SPEC
    rows = book.sketch(:map).lines(chomp: true)
    jar  = rows.index { it.start_with?("jar") }
    assert_equal ["jar — in box,", "    of #{long[0, 91]},", "    of buyer of the whole shop"], rows[jar, 3]
    assert_equal ["lid — in#{" a" * 46}", "    a a a a, of buyer of the whole shop"], rows[jar + 3, 2]
    assert_operator rows.map(&:size).max, :<=, 100
  end

  # Text too long for its row goes on under its own start; a chain of moves goes on from a new row.
  def test_long_text_wraps_and_long_chains_go_on_below
    book = tiny("main.rb" => <<~SPEC)
      product :shop, "a shop"
      actor :buyer, "somebody who buys"
      define :order, "what was bought" do
        states :placed_by_the_buyer_online, :paid_in_full_by_card_or_transfer, :sent_to_the_buyer_by_post
      end
      action :pay, "to pay for an order, by card or by transfer, at once or within the fourteen days the shop " \\
                   "allows", changes: :order, from: :placed_by_the_buyer_online, to: :paid_in_full_by_card_or_transfer,
                   by: :buyer
      action :send, "to send", changes: :order, from: :paid_in_full_by_card_or_transfer,
                    to: :sent_to_the_buyer_by_post, by: :buyer
      scenario :checkout, :buyer, "to get what they chose" do
        step :buyer, :pay
      end
    SPEC
    assert_equal <<~TEXT.chomp, book.sketch(:states, :order)
      order: ──▶ placed_by_the_buyer_online ──pay──▶ paid_in_full_by_card_or_transfer
                 paid_in_full_by_card_or_transfer ──send──▶ sent_to_the_buyer_by_post
    TEXT
    assert_equal ["1. pay (order: placed_by_the_buyer_online → paid_in_full_by_card_or_transfer): to pay for an order,",
                  "   by card or by transfer, at once or within the fourteen days the shop allows"],
                 book.sketch(:scenario, :checkout).lines(chomp: true)[2, 2]
  end

  # From three actors on, or when the columns would leave the system less than half the width, each row starts
  # with its actor; the hero first, the others in the order of their first step, and the system with its services.
  def test_with_three_actors_or_long_names_each_row_starts_with_its_actor
    book = tiny("main.rb" => <<~SPEC)
      product :shop, "a shop"
      actor :buyer, "somebody who buys"
      actor :seller, "somebody who sells"
      actor :courier, "somebody who carries"
      actor :somebody_who_buys_for_the_whole_company, "a buyer"
      actor :somebody_who_sells_to_the_whole_company, "a seller"
      external :bank, "the bank"
      define :order, "what was bought"
      action :pack, "to pack", reads: :order, by: :seller
      action :carry, "to carry", reads: :order, by: :courier
      action :pay, "to pay", reads: :order, by: :buyer, via: :bank do
        effect "the seller is told"
      end
      action :order_much, "to order much", reads: :order, by: :somebody_who_buys_for_the_whole_company
      action :sell_much, "to sell much", reads: :order, by: :somebody_who_sells_to_the_whole_company
      scenario :delivery, :buyer, "to get it home" do
        step :seller, :pack
        step :courier, :carry
        step :buyer, :pay
        step :courier, "rings the bell"
      end
      scenario :wholesale, :somebody_who_buys_for_the_whole_company, "to buy for everybody" do
        step :somebody_who_sells_to_the_whole_company, :sell_much
        step :somebody_who_buys_for_the_whole_company, :order_much
      end
    SPEC
    assert_equal <<~TEXT.chomp, book.sketch(:scenario, :delivery)
      delivery: as buyer I want to get it home
         buyer, seller, courier → shop → bank
      1. seller   pack: to pack
      2. courier  carry: to carry
      3. buyer    pay: to pay
                    → bank
                    • the seller is told
      4. courier  outside the system — rings the bell
      The conditions of each step and what stands along the way: vademecum scenario delivery
    TEXT
    assert_equal ["   somebody_who_buys_for_the_whole_company, somebody_who_sells_to_the_whole_company",
                  "1. somebody_who_sells_to_the_whole_company  sell_much: to sell much"],
                 book.sketch(:scenario, :wholesale).lines(chomp: true)[1, 2]
  end

  # The system stands at the end of the head of a scenario when something stands under it, with its services only when
  # there are any; services too long for the row go on under the first.
  def test_the_head_of_a_scenario_names_the_services_there_are
    clerks = %w[seller packer]
    book = tiny("main.rb" => <<~SPEC)
      product :shop, "a shop"
      actor :buyer, "somebody who buys"
      #{clerks.map { "actor :#{it}, \"somebody who sells\"" }.join("\n")}
      #{(1..5).map { "external :a_service_with_a_long_name_#{it}, \"a service\"" }.join("\n")}
      define :order, "what was bought"
      action :pay, "to pay", reads: :order, by: :buyer do
        effect "the seller is told"
      end
      action :ask, "to ask", reads: :order, by: :buyer do
        #{(1..5).map { "effect \"it is asked\", via: :a_service_with_a_long_name_#{it}" }.join("\n  ")}
      end
      scenario :crowd, :buyer, "to buy" do
        step :buyer, :pay
        #{clerks.map { "step :#{it}, \"waves\"" }.join("\n  ")}
      end
      scenario :alone, :buyer, "to know" do
        step :buyer, :ask
      end
    SPEC
    assert_equal "   buyer, seller, packer → shop", book.sketch(:scenario, :crowd).lines(chomp: true)[1]
    assert_equal ["   buyer     shop → a_service_with_a_long_name_1, a_service_with_a_long_name_2,",
                  "               a_service_with_a_long_name_3, a_service_with_a_long_name_4,",
                  "               a_service_with_a_long_name_5"],
                 book.sketch(:scenario, :alone).lines(chomp: true)[1, 3]
  end

  # What fits its room to the last character stays on its row, and one character more does not.
  def test_what_just_fits_stays_on_its_row
    book = lambda do |more|
      tiny("main.rb" => <<~SPEC, "zone.rb" => <<~AREA)
        product :shop, "a shop"
        actor :buyer, "somebody who buys"
        actor :#{"c" * (45 + more)}, "somebody who looks"
        define :order, "what was bought" do
          states :open, :paid, :#{"e" * (61 + more)}
        end
        action :pay, "to pay", changes: :order, from: :open, to: :paid, by: :buyer
        action :end, "to end", changes: :order, from: :paid, to: :#{"e" * (61 + more)}, by: :buyer
        scenario :look, :#{"c" * (45 + more)}, "to look" do
          step :#{"c" * (45 + more)}, "looks"
        end
      SPEC
        area :yard, "an area"
        define :"#{"g" * 40} #{"h" * (50 + more)}", "a thing with a long name"
        define :jar, "a jar", in: :"#{"g" * 40} #{"h" * (50 + more)}"
      AREA
    end
    fits, over = book.(0), book.(1)
    assert_equal "order: ──▶ open ──pay──▶ paid ──end──▶ #{"e" * 61}", fits.sketch(:states, :order)
    assert_equal 100, fits.sketch(:states, :order).size
    assert_equal ["order: ──▶ open ──pay──▶ paid", "           paid ──end──▶ #{"e" * 62}"],
                 over.sketch(:states, :order).lines(chomp: true)
    assert_equal ["   #{"c" * 45}", "1. outside the system — looks"],
                 fits.sketch(:scenario, :look).lines(chomp: true)[1, 2]
    assert_equal "1. #{"c" * 46}  outside the system — looks", over.sketch(:scenario, :look).lines(chomp: true)[2]
    assert_equal ["  jar —", "      in #{"g" * 40} #{"h" * 50}"], fits.sketch(:map, :yard).lines(chomp: true).last(2)
    assert_equal ["  jar — in #{"g" * 40}", "      #{"h" * 51}"], over.sketch(:map, :yard).lines(chomp: true).last(2)
    grid = tiny("main.rb" => <<~SPEC).sketch
      product :shop, "a shop"
      actor :#{"b" * 30}, "somebody who buys"
      define :order, "what was bought"
      action :#{"f" * 40}, "to look at it", reads: :order, by: :#{"b" * 30}
    SPEC
    assert_includes grid, "\n  #{"f" * 40}  yes#{" " * 29}to look at it\n"
  end

  def test_who_may_do_what_under_the_areas
    book = tiny("main.rb" => SHOP, "care.rb" => CARE, "promotion.rb" => PROMOTION)
    assert_includes book.sketch, ["             buyer  clerk",
                                  "across areas",
                                  "  buy        yes           to place an order",
                                  "  pay        yes           to pay for an order",
                                  "  send              yes    to send an order",
                                  "  refund            yes    to give the money back",
                                  "care",
                                  "  complain          yes    to take a complaint",
                                  "promotion",
                                  "  advertise         yes    to advertise the shop", ""].join("\n")
  end

  # Too little room left at the end of the row: the definition goes on a line of its own under it.
  def test_who_may_do_what_with_many_roles
    book = tiny("main.rb" => <<~SPEC)
      product :diner, "a diner"
      actor :staff, "somebody who works here" do
        #{%i[cook waiter cashier manager cleaner host night_supervisor].map { %(role :#{it}, "a role") }.join("\n  ")}
      end
      define :till, "the till"
      action :open_the_till, "to open the till at the start of the day, counting the float", reads: :till, by: :cashier
      action :close_the_till, "to close the till", reads: :till, by: [:manager, :night_supervisor]
    SPEC
    assert_includes book.sketch, ["                  cook  waiter  cashier  manager  cleaner  host  night_supervisor",
                                  "  open_the_till                 yes",
                                  "    to open the till at the start of the day, counting the float",
                                  "  close_the_till                         yes                     yes",
                                  "    to close the till", ""].join("\n")
  end

  def test_every_sketch_in_the_order_of_the_drawn_document
    whole = @shop.sketch
    headings = whole.lines(chomp: true).grep(/\A── /).map { it.sub(/ ─+\z/, "").delete_prefix("── ") }
    assert_equal ["map", "who may do what", "states of order", "scenario checkout, across areas",
                  "scenario gift, across areas", "scenario exchange, across areas", "journey shopping"], headings
    assert_includes whole, ["          buyer  clerk", "  buy     yes           to place an order"].join("\n")
    [@shop.sketch(:map), @shop.sketch(:states, :order), *%i[checkout gift exchange shopping].map do
      @shop.sketch(:scenario, it)
    end].each { assert_includes whole, "\n#{it}\n" }
  end

  # The whole sketch holds every scenario, journey and life and the map of the whole as each prints alone, so its
  # lines and those of the maps of each area and place are every line there is.
  def test_every_line_of_both_examples_fits_100_characters_and_comes_out_the_same_twice
    BOOKS.each do |example, book|
      whole = book.sketch
      alone, maps = sketches(book).drop(1).partition { !(it[0] in [:map, _]) }
      alone.each { |what, text| assert_includes "\n#{whole}", "\n#{text}\n", "#{example} #{what}: in the whole" }
      [[[], whole], *maps].each do |what, text|
        text.lines(chomp: true).each do |line|
          assert_operator line.size, :<=, 100, "#{example} #{what}: #{line}"
          refute_match(/\s\z/, line, "#{example} #{what}: a space at the end")
          refute_match(/[\t\e]/, line, "#{example} #{what}: no tabs or escape codes")
        end
        assert_equal text, book.sketch(*what), "#{example} #{what}: the same twice"
      end
    end
  end

  # Both forms are written from the same facts (draw.rb): a step, a call, an effect, a move, a start, a place or a tie
  # that one of them gained or lost without the other shows up here as two numbers that differ.
  def test_a_sketch_shows_what_the_drawing_of_the_same_kind_shows
    BOOKS.each do |example, book|
      system = book.lines(:product).first.name
      sketches(book).each do |what, text|
        drawn, rows = book.draw(*what), text.lines(chomp: true)
        mermaid, sketched =
          case what
          in [:scenario, name] if book.sort(name) == :scenario   # steps, calls, effects said, effects left out
            [[drawn.lines.grep(/->>p_#{system}:|Note over/), drawn.lines.grep(/p_#{system}->>/), drawn.scan("• "),
              drawn.scan("… and")],
             [rows.grep(/\A *\d+\. /), rows.grep(/\A +→ /), rows.grep(/\A +• /), rows.grep(/\A +… and/)]]
          in [:scenario, _]                                      # scenarios of a journey, their steps
            [[drawn.scan("subgraph g_"), drawn.lines.grep(/\A    j_\w+\(?\[/)],
             [rows.grep(/\A\d+\. /), rows.grep(/\A   \S+  /)]]
          in [:states, _]                                        # moves, starts, states nothing leads to
            [[drawn.lines.grep(/-->/).grep_v(/\[\*\]/), drawn.scan("[*] -->"), drawn.scan("nothing leads here")],
             [text.scan(/──[^─▶].*?──▶/), rows.grep(/\A(?:\S+:)? +──▶ /), text.scan("nothing leads here")]]
          in []                                                  # one heading per drawing, one row per action
            actions = book.names(:action)
            [[[*drawn.scan("```mermaid"), "the table, drawn without a fence"], drawn.scan(/^\| [^|]* \| `\w+` \|/)],
             [rows.grep(/\A── /), rows.select { |row| actions.any? { row.start_with?("  #{it} ") } }]]
          in [:map, *]                                           # entities, places, areas, ties, marks in and of
            [[drawn.scan(/^\s+n_\w+\(?\["/), drawn.scan(/^\s+n_\w+\["[^"]*?<br\/>place\b/), drawn.scan("subgraph a_"),
              drawn.scan(/ (?:-->|\.->) /), drawn.scan(/<br\/>(?:in|of) /)],
             [rows.grep_v(/▶|\(area\)\z/), rows.grep(/\(place\)/), rows.grep(/\(area\)\z/), rows.grep(/▶/),
              text.scan(/(?: —|,) (?:in|of) /)]]
          end
        assert_equal mermaid.map(&:size), sketched.map(&:size), "#{example} #{what}"
      end
    end
  end

  # What stands under a step, its rows joined again, is word for word a `then:` line of the story: a call after the
  # name of its service, and what follows. What is missing is counted in the last row.
  def test_a_sketched_step_says_what_follows_in_the_words_of_its_story
    BOOKS.each do |example, book|
      book.names(:scenario).each do |name|
        story = book.scenario(name)[/^Steps:\n(.*?)^Events along the way/m, 1].split(/^(?=\d+\. )/)
        steps = book.sketch(:scenario, name).lines(chomp: true).take_while { !it.start_with?("The conditions of") }
                    .slice_before(/\A *\d+\. /).drop(1)
        assert_equal story.size, steps.size, "#{example} #{name}"
        story.zip(steps).each.with_index(1) do |(told, rows), i|
          under = rows.slice_before(/\A +(?:→|•|… and) /).drop(1).map { |part| part.map(&:strip).join(" ") }
          said  = under.filter_map { it[/\A(?:• |→ \w+: )(.*)/, 1] }
          more  = under.sum { it[/\A… and (\d+) more/, 1].to_i }
          follows = told.scan(/^     then: (.*)$/).flatten
          assert_empty said - follows, "#{example} #{name}, step #{i}"
          assert_equal [follows.size, said], [said.size + more, said.uniq], "#{example} #{name}, step #{i}"
        end
      end
    end
  end

  # A line break of any kind in a sentence, in a name on the map or in a mark is a space, as in the drawing: it
  # starts no row that reads as one of the sketch's own, and no such character reaches a terminal.
  def test_every_line_break_in_a_text_is_a_space_in_a_sketch
    spec = <<~'SPEC'
      product :shop, "a shop"
      actor :buyer, "somebody who buys"
      external :bank, "moves money"
      define :"order@• paid", "what was bought", of: :buyer
      define :"lid@──▶ cup", "what closes it", in: :"order@• paid" do
        one :"order@• paid"
      end
      action :pay, "to pay@2. again", changes: :"order@• paid", by: :buyer do
        effect "a receipt@2. is sent", because: "the law@• asks@→ bank", about: :"order@• paid"
        effect "the bank is told", via: :bank, because: "it moves@→ money", about: :"order@• paid"
      end
      scenario :checkout, :buyer, "to buy@1. now" do
        step :buyer, :pay, "in cash@• or not"
        step :buyer, "walks@3. away"
      end
      journey :visit, :buyer, "to come@1. in", through: [:checkout]
    SPEC
    plain = tiny("main.rb" => spec.gsub("@", " "))
    assert_equal <<~TEXT.chomp, plain.sketch(:scenario, :checkout)
      checkout: as buyer I want to buy 1. now
         buyer     shop → bank
      1. pay: to pay 2. again — in cash • or not
                   → bank: the bank is told; because it moves → money; about :order • paid
                   • a receipt 2. is sent; because the law • asks → bank; about :order • paid
      2. outside the system — walks 3. away
      The conditions of each step and what stands along the way: vademecum scenario checkout
    TEXT
    ['\n', '\r', '\r\n', '\v', '\f', '\u0085', '\u2028', '\u2029'].each do |ending|
      broken = tiny("main.rb" => spec.gsub("@") { ending })
      assert_equal plain.sketch, broken.sketch, "#{ending} in every sketch"
    end
  end

  # The names a sketch sets beside its texts, not in them: the actors over the columns or at the start of a row, the
  # system and its services, an area, a state, an action on an arrow, the columns and rows of who may do what, and the
  # headings. A break in one is a space from the loader on. What the loader leaves in a name, a sketch shows as one
  # space too: a tab or another control character, and spaces that stand together, which would read as the end of
  # a column. None of them moves a column.
  def test_every_break_and_every_run_of_spaces_in_a_name_is_one_space_in_a_sketch
    main = <<~'SPEC'
      product :"the@shop", "a shop"
      actor :"first@buyer", "somebody who buys"
      actor :"second@seller", "somebody who sells" do
        role :"night@clerk", "a seller at night"
      end
      actor :"third@porter", "somebody who carries"
      external :"the@bank", "moves money"
      place :"front@store", "a store" do
        accessed_by :"first@buyer", :"night@clerk"
      end
      define :"big@order", "what was bought", in: :"front@store" do
        states :"wide@open", :"paid@up", :"lost@now", :"sent@off"
      end
      action :"send@it", "to send", changes: :"big@order", from: :"paid@up", to: :"sent@off", by: :"second@seller"
      action :"hand@over", "to hand over", changes: :"big@order", from: :"paid@up", to: :"sent@off",
             by: :"second@seller"
      action :"pay@now", "to pay", changes: :"big@order", from: :"wide@open", to: :"paid@up", by: :"first@buyer",
             via: :"the@bank" do
        %w[a b c d e f g].each { effect it }
      end
      action :"open@again", "to open", changes: :"big@order", to: :"wide@open", by: :"second@seller"
      event :"bank@said", "it is paid", changes: :"big@order", from: :"wide@open", to: :"paid@up"
      scenario :"buy@it", :"first@buyer", "to buy" do
        step :"first@buyer", :"pay@now"
        step :"second@seller", :"open@again"
      end
      journey :"visit@us", :"first@buyer", "to come", through: [:"buy@it", :"carry@it"]
    SPEC
    zone = <<~'SPEC'
      area :"back@yard", "where parcels wait"
      define :"small@crate", "a crate"
      action :"lift@up", "to lift", changes: :"small@crate", by: :"third@porter"
      scenario :"carry@it", :"first@buyer", "to get it home" do
        step :"third@porter", :"lift@up"
        step :"second@seller", "waves"
        step :"first@buyer", :"pay@now"
      end
    SPEC
    bare  = %(area :"empty@shelf", "a shelf"\naction :"look@up", "to look", reads: :"big@order", by: :"third@porter"\n)
    asked = [[], [:map], [:map, "empty@shelf"], [:map, "back@yard"], [:map, "front@store"],
             [:states, "big@order"], [:states, "small@crate"], [:scenario, "buy@it"], [:scenario, "carry@it"],
             [:scenario, "visit@us"]]
    shown = lambda do |ending|
      files = { "main.rb" => main, "zone.rb" => zone, "bare.rb" => bare }
      book  = tiny(files.transform_values { |text| text.gsub("@") { ending } })
      with  = ending == " " ? ending : %("#{ending}").undump
      asked.map { |kind, name| book.sketch(*kind, *name&.sub("@") { with }&.then { Vademecum.one_line(it.to_sym) }) }
    end
    plain = shown.(" ")
    ["first buyer  second seller  the shop → the bank", "… and 2 more: about pay now", "back yard (area)",
     "big order: ──▶ wide open ──pay now──▶ paid up",
     "\n#{" " * 38}paid up ──hand over──▶ sent off", "lost now — nothing leads here", "night clerk ┄┄belongs┄┄▶",
     "first buyer, third porter, second seller → the shop", "not stated: :small crate has no states",
     "not stated: nothing lives in :empty shelf",
     "── scenario carry it, area back yard ─"].each { assert_includes plain.join("\n"), it }
    ['\n', '\r', '\r\n', '\v', '\f', '\u0085', '\u2028', '\u2029', '\t', '\u0001', '  ', ' \u202e'].each do |ending|
      asked.zip(plain, shown.(ending)) { |what, told, broken| assert_equal told, broken, "#{ending} in #{what}" }
    end
  end

  # The names and texts of a sketch hold no character that sets what follows it in another order, and no control
  # character, a tab and an escape among them, which a terminal would obey.
  def test_a_sketch_holds_no_character_that_moves_or_hides_its_text
    shown = lambda do |character|
      zone = %(area :"back#{character}", "a yard"\ndefine :box, "a box"\n)
      tiny("main.rb" => <<~'SPEC'.gsub("@") { character }, "zone.rb" => zone).sketch
        product :"the-@shop", "a shop"
        actor :"first-@buyer", "somebody who buys"
        external :"the-@bank", "moves money"
        define :"big-@order", "what was bought", of: :"first-@buyer" do
          states :"wide-@open", :"paid-@up", :"lost-@now"
        end
        action :"pay-@now", "to pay@it", changes: :"big-@order", from: :"wide-@open", to: :"paid-@up",
               by: :"first-@buyer", via: :"the-@bank"
        scenario :"buy-@it", :"first-@buyer", "to buy@it" do
          step :"first-@buyer", :"pay-@now", "in cash@now"
        end
        journey :"visit-@us", :"first-@buyer", "to come@in", through: [:"buy-@it"]
      SPEC
    end
    [*"\u202a".."\u202e", *"\u2066".."\u2069"].each { assert_equal shown.(""), shown.(it), it.dump }
    [*0x00..0x1f, *0x7f..0x9f].map { it.chr(Encoding::UTF_8) }.each { assert_equal shown.(" "), shown.(it), it.dump }
    assert_includes shown.("\u200f"), "in cash\u200fnow"
    bare = tiny("main.rb" => <<~SPEC).sketch(:scenario, :browse)
      product :shop, "a shop"
      actor :buyer, "somebody who buys"
      define :order, "what was bought"
      action :look, "to look", reads: :order, by: :buyer do
        effect "\u202e"
      end
      scenario :browse, :buyer, "to see" do
        step :buyer, :look
      end
    SPEC
    assert_equal "#{" " * 13}•", bare.lines(chomp: true)[3], "a text of nothing else leaves its bullet, and no space"
  end

  # The sketches docs/visualizing.md shows are what the tool prints for them today.
  def test_the_guide_shows_what_the_tool_prints
    guide = File.read(File.join(ROOT, "docs", "visualizing.md"), encoding: Encoding::UTF_8)
    block = guide[/^\$ vademecum sketch .*?(?=^```$)/m]
    parts = block.to_s.split(/^(?=\$ )/)
    refute_empty parts, "a sample in docs/visualizing.md"
    parts.each do |part|
      command, *rows = part.lines(chomp: true)
      kind, name, dir = command.split.drop(3)
      assert_equal BOOKS.fetch(File.basename(dir)).sketch(kind.to_sym, name.to_sym), rows.join("\n"), command
    end
  end

  def test_a_name_the_spec_does_not_know
    book = BOOKS["campfire"]
    assert_raises(Vademecum::Unknown) { book.sketch(:scenario, :no_such) }
    assert_raises(Vademecum::Unknown) { book.sketch(:map, :message) }   # a map is of the product, an area or a place
    assert_equal book.draw(:states, :room), book.sketch(:states, :room)
  end

  private
    # Every sketch of a spec one by one, [[kind, name], text]: all of them first, then the map of the whole.
    def sketches(book)
      living = book.lines(:actor, :place, :define).select do |line|
        book.locals.any? { it.owner == line.name && it.sort == :state }
      end
      kinds = [[], [:map], *book.names(:area, :place).map { [:map, it] },
               *book.names(:scenario, :journey).map { [:scenario, it] }, *living.map { [:states, it.name] }]
      kinds.map { [it, book.sketch(*it)] }
    end

    def tiny(files)
      Dir.mktmpdir("vademecum-sketch") do |dir|
        files.each { |name, source| File.write(File.join(dir, name), source) }
        Vademecum.load(dir)
      end
    end
end
