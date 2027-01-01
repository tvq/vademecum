# frozen_string_literal: true

# The drawings: every scenario, journey, life and map of both examples comes out as a Mermaid diagram of the right
# kind, and no name or sentence can break the diagram it is written into or add to it a statement, a link, markup,
# math, an icon or a directive of its own. Whether Mermaid accepts the text is checked by rendering it (see
# docs/visualizing.md), not here.
# Run: ruby test/draw_test.rb   (TMPDIR decides where the files go)

require "minitest/autorun"
require "tmpdir"
require_relative "../lib/vademecum"

class DrawTest < Minitest::Test
  ROOT     = File.expand_path("..", __dir__)
  CAMPFIRE = Vademecum.load(File.join(ROOT, "examples", "campfire"))
  BOOKS    = [CAMPFIRE, Vademecum.load(File.join(ROOT, "examples", "accounting"))].freeze
  # Every line draw writes after the first: an id is letters, digits and _, a quoted label holds no quote, and the rest
  # of a line is the text of its label.
  STATEMENT = /\A\ {2,}(?:actor\ p_\w+\ as\ |participant\ p_\w+\ as\ |p_\w+->>p_\w+:\ |
                        Note\ (?:over|right\ of)\ p_\w+:\ |(?:s_\w+|any)\ -->\ s_\w+:\ |note\ right\ of\ s_\w+:\ ).*\z |
               \A\ {2,}(?:subgraph\ (?:a|g\d*)_\w+\["[^"]*"\]|direction\ TB|end|
                        (?:g\d*_\w+\ -->\ g|j\d*_\w+\ -->\ j)\d*_\w+|
                        (?:n|j\d*)_\w+(?:\["[^"]*"\]|\(\["[^"]*"\]\))|
                        n_\w+\ (?:--\ "[^"]*"\ -->|-\.\ "[^"]*"\ \.->)\ n_\w+|
                        state\ "[^"]*"\ as\ (?:s_\w+|any)|\[\*\]\ -->\ s_\w+)\z/x
  # The line of settings at the top of every drawing of a scenario, between the two that mark it: draw's own, and the
  # same in all of them. The margins and the boxes of the participants are narrower than Mermaid's own, and the font is
  # named, so that Mermaid measures a text in the font it draws it in.
  SETTINGS = <<~TEXT.chomp
    ---
    config: {fontFamily: "trebuchet ms, verdana, arial, sans-serif", sequence: {actorMargin: 10, width: 100}}
    ---
  TEXT
  # The same at the top of every drawing of a journey: room for the second row of a scenario's title, which Mermaid 11
  # sets under the first step without it.
  TITLED = <<~TEXT.chomp
    ---
    config: {flowchart: {subGraphTitleMargin: {top: 0, bottom: 24}}}
    ---
  TEXT
  # A spec whose names and sentences try to end their line or their label and add a click, a link, a style, a
  # directive or markup to the drawing they stand in.
  INJECT = { "main.rb" => <<~'SPEC', "zone.rb" => <<~'SPEC' }.freeze
    product :"shop<a href=https://e.x/s>", "a shop\n  click p_x href \"https://e.x/p\""
    actor :"buyer\n  click p_buyer href \"https://e.x/b\"", "somebody who buys" do
      role :"vip<b>\"]\n  style n_x fill:red", "a buyer who comes often"
    end
    external :"bank%%{init: {\"theme\": \"dark\"}}%%", "a bank"
    external :"post\r  link p_shop: Home @ https://e.x/cr", "a post office, whose name holds a carriage return alone"
    define :"a b", "a name that is not a word"
    define :a_b, "a word that the name before it is nearly"
    define :x612062, "a word that holds the bytes of a name in hex"
    place :"stall\"]\r\n  style n_x fill:red", "a stall" do
      accessed_by :"buyer\n  click p_buyer href \"https://e.x/b\"", :"vip<b>\"]\n  style n_x fill:red"
    end
    define :"order;\u2028classDef x fill:red", "what was bought", in: :"stall\"]\r\n  style n_x fill:red",
           of: :"buyer\n  click p_buyer href \"https://e.x/b\"" do
      one :"payer\n  %%{init: {}}%%", "who pays", is: :"buyer\n  click p_buyer href \"https://e.x/b\""
      states "open\n  [*] --> s_x": "open", "</pre>": "paid", "lost\n  click s_x href \"https://e.x/n\"": "lost"
    end
    action :"pay\n  link p_x: Home @ https://e.x/l", "to pay %%{init: {\"securityLevel\": \"loose\"}}%% <b>now</b>",
           changes: :"order;\u2028classDef x fill:red", from: :"open\n  [*] --> s_x", to: :"</pre>",
           by: :"buyer\n  click p_buyer href \"https://e.x/b\"", via: :"bank%%{init: {\"theme\": \"dark\"}}%%" do
      effect "a receipt <a href=https://e.x/e>e</a>;\n  click p_x href", via: :"bank%%{init: {\"theme\": \"dark\"}}%%"
      effect "the order is paid %%{init: {}}%%", about: :"order;\u2028classDef x fill:red",
             because: "the <i>law</i>;\n  click p_x href \"https://e.x/why\"\r\n  %%{init: {\"theme\": \"dark\"}}%%"
      effect "a parcel is sent", via: :"post\r  link p_shop: Home @ https://e.x/cr",
             because: "it is <u>heavy</u>\r  link p_shop: Why @ https://e.x/r",
             about: :"stall\"]\r\n  style n_x fill:red"
      effect "a mail is sent"
      effect "the stock goes down"
      effect "a point is earned"
      effect "the shelf is filled"
      effect "a thank-you is shown"
    end
    scenario :"checkout\n  %%{init: {}}%%", :"buyer\n  click p_buyer href \"https://e.x/b\"", "to buy <i>" do
      step :"buyer\n  click p_buyer href \"https://e.x/b\"", :"pay\n  link p_x: Home @ https://e.x/l", "types <b>"
      step :"buyer\n  click p_buyer href \"https://e.x/b\"", "walks away\r\n  click p_x href \"https://e.x/w\""
    end
    journey :"visit<x>", :"buyer\n  click p_buyer href \"https://e.x/b\"", "to look and buy",
            through: [:"browse\n  click g_b call alert()", :"checkout\n  %%{init: {}}%%"]
  SPEC
    area :"zone<i>\n  click a_z href \"https://e.x/z\"", "an area whose name ends its line"
    define :"crate<i>\n  click n_c href \"https://e.x/c\"", "a crate, so that the area is drawn as a box"
    action :"look%%", "<img src=https://e.x/i.png> %%{init: {}}%%", reads: :"order;\u2028classDef x fill:red",
           by: :"buyer\n  click p_buyer href \"https://e.x/b\""
    scenario :"browse\n  click g_b call alert()", :"buyer\n  click p_buyer href \"https://e.x/b\"", "to look" do
      step :"buyer\n  click p_buyer href \"https://e.x/b\"", :"look%%"
    end
  SPEC
  # A spec whose names and sentences are written in Mermaid's own syntaxes of a label: a Markdown string, math, an
  # icon, a choice of states, and a direction, which Mermaid takes for the statement of a whole line (also across a
  # next line, U+0085, which is a line break and not a space to JavaScript).
  SYNTAX = <<~'SPEC'
    product :shop, "a shop"
    actor :buyer, "somebody who buys"
    actor :"direction TB", "an actor named as a direction"
    define :"`bold`", "a thing named as a Markdown string"
    define :"$$\\color{red}{\\Huge X}$$", "a thing named as math"
    define :"fa:fa-car", "a thing named as an icon"
    define :"a direction LR b", "a thing whose name holds a direction"
    define :box, "a thing whose marks are both of these", in: :"`bold`", of: :"direction TB"
    define :bin, "a thing whose marks are both of these", in: :"$$\\color{red}{\\Huge X}$$", of: :"direction TB"
    define :van, "a thing whose marks are both of these", in: :"fa:fa-car", of: :"direction TB"
    define :way, "a thing whose marks are both of these", in: :"a direction LR b", of: :"direction TB"
    define :order, "what was bought" do
      states open: "open", paid: "paid", "go direction lr": "a direction", "x [[choice]]": "a choice"
    end
    external :bank, "a bank"
    action :pay, "to pay `fast` $$\\Huge Y$$ fa:fa-bolt", changes: :order, from: :open, to: :paid, by: :buyer do
      effect "a note", because: "a `why` $$\\Huge Z$$ fa:fa-bell [[x]], direction LR",
             about: :"$$\\color{red}{\\Huge X}$$"
      effect "a call", because: "a `call` $$\\Huge C$$ fas:fa-phone, direction\u0085TD", via: :bank,
             about: :"a direction LR b"
    end
    action :"turn direction RL", "to turn", changes: :order, from: :paid, to: :"go direction lr", by: :buyer
    action :choose, "to choose", changes: :order, from: :"go direction lr", to: :"x [[choice]]", by: :buyer
    scenario :browse, :buyer, "to look, direction RL" do
      step :buyer, :pay, "pays, direction\tTB, and `then` $$x$$"
      step :buyer, "walks away DIRECTION\u0085BT"
    end
    scenario :checkout, :buyer, "to buy" do
      step :buyer, :pay
    end
    journey :visit, :buyer, "to come", through: %i[browse checkout]
  SPEC
  # What Mermaid takes for a statement of the direction, wherever it stands in a line of a flowchart or a state diagram.
  # Its spaces are those of JavaScript, where U+FEFF is one too.
  DIRECTION = /direction[[:space:]\ufeff]+(?:TB|BT|RL|LR|TD)/i
  # The characters that show as nothing or as a space, or that draw takes out or makes a space, and the words and marks
  # that draw looks for in a text.
  UNSEEN  = ["\u00a0", "\u00ad", *"\u200b".."\u200d", "\u2060", "\ufeff", "\u180e", *"\u2000".."\u200a", "\u202f",
             "\u205f", "\u3000", "\u0000", "\u202e"].freeze
  LOOKED_FOR = ["direction LR", "style x:#a;", "classDef x:#a;", "linkStyle 0 x:#a;", "wrap: a", "nowrap: a",
                "click a href", "subgraph x", "end", "fa:fa-car", "fas:fa-x", "%%{init: 1}%%", "$$x$$", "[[x]]",
                '\nx', "&lt;", "\ufb02\u00b0lt\u00b6\u00df", "::", "*x*", "_x_", "`x`", "<b>x"].freeze

  def test_every_scenario_is_a_sequence_and_every_journey_a_strip
    BOOKS.each do |book|
      book.names(:scenario).each { assert_match(/\AsequenceDiagram\n/, own(book.draw(:scenario, it)), it) }
      book.names(:journey).each { assert_match(/\Aflowchart TB\n  subgraph /, own(book.draw(:scenario, it)), it) }
    end
  end

  # The settings stand once, at the top of a scenario and of a journey, each its own, and of no other drawing, and
  # whatever a spec says, they are the same: a name or a sentence neither changes them nor adds one of its own. They are
  # no directive (%%{init: …}%%): on a page whose first drawing has one, Mermaid looks for the kind of the drawing
  # before it knows any and draws nothing.
  def test_every_scenario_and_every_journey_starts_with_the_same_settings
    [*BOOKS, tiny(*INJECT.values_at("main.rb", "zone.rb")), tiny(SYNTAX)].each do |book|
      scenarios = book.names(:scenario).map { book.draw(:scenario, it) }
      refute_empty scenarios
      scenarios.each { assert_operator it, :start_with?, "#{SETTINGS}\nsequenceDiagram\n" }
      journeys = book.names(:journey).map { book.draw(:scenario, it) }
      journeys.each { assert_operator it, :start_with?, "#{TITLED}\nflowchart TB\n" }
      assert_empty (every_drawing(book) - scenarios - journeys).grep(/^\s*(?:---|config:)/)
      assert_empty every_drawing(book).map { own(it) }.grep(/^\s*(?:---|config:)|%%/)
      assert_equal scenarios.size, book.draw.scan("```mermaid\n#{SETTINGS}\n").size, "in the whole document too"
    end
  end

  # A row of a note or of the label of an arrow has at most 30 characters, unless it is one word. The cut changes rows
  # and never words: each arrow and each note over a person says its step, word for word. The test below holds the same
  # for the effects.
  def test_the_texts_of_a_scenario_are_cut_into_short_rows
    BOOKS.each do |book|
      book.names(:scenario).each do |name|
        labels = book.draw(:scenario, name).scan(/^  (?:Note [^:]*|\w+->>\w+): (.*)$/).flatten
        labels.flat_map { it.split("<br/>") }.each do |row|
          assert shown(row).size <= 30 || !row.delete_prefix("• ").include?(" "), "#{name}: #{row}"
        end
        steps = book.draw(:scenario, name)
                    .scan(/^  (?:p_\w+->>p_#{book.lines(:product).first.name}|Note over p_\w+): (.*)$/).flatten
        assert_equal book.send(:scene_of, book.intro(name)).steps.map(&:text), steps.map { shown(it) }, name
      end
    end
  end

  # A row is as long as what it shows: a code is the one character it stands for, and a word joiner, which shows as
  # nothing, is none.
  def test_a_code_counts_in_a_row_as_what_it_shows
    drawn = tiny(<<~'SPEC')
      product :shop, "a shop"
      actor :buyer, "somebody who buys"
      scenario :look, :buyer, "to <a> <b> <c> <d> <e> <f> <g> &lt; <h> <i> <j>" do
        step :buyer, 'a;b; "c" <d> #e $$f \n g; h; i j'
      end
      journey :visit, :buyer, "to come", through: [:look]
    SPEC
    note = drawn.draw(:scenario, :look)[/^  Note over p_buyer: (.*)$/, 1].split("<br/>").map { shown(it) }
    assert_equal ['a;b; "c" <d> #e $$f \n g; h; i', "j"], note
    assert_equal 30, note.first.size
    trip = drawn.draw(:scenario, :visit)
    assert_equal ["1. look: to <a> <b> <c> <d> <e> <f> <g> &lt;", "<h> <i> <j>"],
                 trip[/^  subgraph g_look\["(.*)"\]$/, 1].split("<br/>").map { shown(it) }
    assert_equal ['buyer: a;b; "c" <d> #e $$f \n g; h; i j'],
                 trip[/^    j_look_0\(\["(.*)"\]\)$/, 1].split("<br/>").map { shown(it) }
  end

  # The bullet of an effect stands with its first word, however long that word is: alone on a row it would read as an
  # effect of its own, with nothing in it.
  def test_a_bullet_stands_with_its_first_word
    drawn = tiny(<<~SPEC).draw(:scenario, :gift)
      product :shop, "a shop"
      actor :buyer, "somebody who buys"
      define :order, "what was bought"
      action :wrap, "to pack", changes: :order, by: :buyer do
        effect "#{"a" * 27} b"
        effect "#{"c" * 28} d"
        effect "#{"e" * 29} f"
        effect "#{"g" * 40} h • i"
      end
      scenario :gift, :buyer, "to give" do
        step :buyer, :wrap
      end
    SPEC
    assert_equal ["• #{"a" * 27}", "b", "• #{"c" * 28}", "d", "• #{"e" * 29}", "f", "• #{"g" * 40}", "h • i"],
                 drawn[/^  Note right of p_shop: (.*)$/, 1].split("<br/>")
  end

  # The settings of a journey make room for two rows of a title and no more, so a title has at most two: a long one has
  # longer rows, and its box is wider. Every word of the name and the goal is there.
  def test_a_title_in_a_journey_has_at_most_two_rows_and_all_its_words
    long = tiny(<<~SPEC)
      product :shop, "a shop"
      actor :buyer, "somebody who buys"
      scenario :look, :buyer, "to see #{"whatever there is; " * 20}and more" do
        step :buyer, "walks in"
      end
      scenario :"a#{"_b" * 40} #{"c" * 50}", :buyer, "to #{"d" * 60}" do
        step :buyer, "walks in"
      end
      journey :visit, :buyer, "to come", through: [:look, :"a#{"_b" * 40} #{"c" * 50}"]
    SPEC
    [*BOOKS, long].each do |book|
      book.lines(:journey).each do |journey|
        titles = book.draw(:scenario, journey.name).scan(/^  subgraph \w+\["(.*)"\]$/).flatten
        titles.each { assert_operator it.split("<br/>").size, :<=, 2, it }
        parts = journey.opts[:through].map { book.intro(it) }
        assert_equal parts.map.with_index(1) { |part, i| "#{i}. #{part.name}: #{part.text}" }, titles.map { shown(it) }
      end
    end
  end

  # A journey may go through one scenario more than once. Each time is a box of its own, with its steps, in the order
  # of the journey: a second box of the same id Mermaid would lay over the first, and the order would run back to it.
  # The ids of a scenario that comes back hold the number of the leg, which no name can write.
  def test_a_journey_draws_a_scenario_as_often_as_it_goes_through_it
    book = tiny(<<~SPEC)
      product :shop, "a shop"
      actor :buyer, "somebody who buys"
      scenario :browse, :buyer, "to look" do
        step :buyer, "walks in"
        step :buyer, "looks around"
      end
      scenario :buy, :buyer, "to buy" do
        step :buyer, "pays"
      end
      journey :day, :buyer, "to spend a day", through: %i[browse buy browse browse]
    SPEC
    drawn = book.draw(:scenario, :day)
    assert_inert drawn
    rows  = drawn.lines(chomp: true)
    boxes = rows.filter_map { it.match(/\A  subgraph (\w+)\["(.*)"\]\z/)&.captures }
    assert_equal ["1. browse: to look", "2. buy: to buy", "3. browse: to look", "4. browse: to look"], boxes.map(&:last)
    ids = boxes.map(&:first)
    assert_equal %w[g_browse g_buy g3_browse g4_browse], ids, "a scenario that comes once has no number"
    assert_equal ids.each_cons(2).map { "  #{_1} --> #{_2}" }, rows.grep(/\A  g\d*_\w+ -->/)
    steps = rows.grep(/\A    j\d*_\w+\(/)
    assert_equal ["walks in", "looks around", "pays", *["walks in", "looks around"] * 2],
                 steps.map { it[/buyer: (.*)"\]\)\z/, 1] }
    assert_equal steps.size, steps.map { it[/\w+/] }.uniq.size, "each step an id of its own"
    assert_equal ["1. browse", "2. buy", "3. browse", "4. browse"],
                 book.sketch(:scenario, :day).scan(/^\d+\. \w+/), "as the sketch says"
  end

  def test_a_scenario_names_everybody_who_takes_part
    drawn = CAMPFIRE.draw(:scenario, :ask_bot)
    %w[p_member p_bot p_campfire p_push_service].each { assert_includes drawn, " #{it} as ", it }
    assert_operator drawn.index("actor p_member"), :<, drawn.index("participant p_campfire"),
                    "the hero stands by the system"
    assert_includes drawn, "p_member->>p_campfire: post:"
    assert_includes drawn, "Note over p_bot:"
  end

  def test_a_long_list_of_effects_is_cut_and_says_so
    note = CAMPFIRE.draw(:scenario, :ask_bot).lines.grep(/Note right of p_campfire/).first
    assert_equal Vademecum::Book::SHOWN, note.scan("•").size
    assert_match(/and \d+ more: about post/, note)
  end

  # The effects on the call arrows, in the note and left out of it are the `then:` lines of the story, step by step:
  # each word for word, with its condition, why and what it is about, all of them and none twice.
  def test_a_drawn_step_says_what_follows_in_the_words_of_its_story
    BOOKS.each do |book|
      book.names(:scenario).each do |name|
        story = book.scenario(name)[/^Steps:\n(.*?)^Events along the way/m, 1].split(/^(?=\d+\. )/)
        steps = book.send(:scene_of, book.intro(name)).steps
        drawn = drawn_effects(book, name)
        assert_equal [story.size] * 2, [steps.size, drawn.size], name
        story.zip(steps, drawn).each.with_index(1) do |(told, step, (calls, said)), i|
          follows = told.scan(/^     then: (.*)$/).flatten
          assert_empty [*calls, *said] - follows, "#{name}, step #{i}: each in the words of the story"
          assert_equal follows.sort, [*calls, *said, *step.rest].sort, "#{name}, step #{i}"
          assert_equal step.rest.size, step.more, "#{name}, step #{i}"
        end
      end
    end
  end

  def test_a_note_and_a_call_say_when_why_and_about_what
    drawn = tiny(<<~SPEC).draw(:scenario, :checkout)
      product :shop, "a shop"
      actor :buyer, "somebody who buys"
      external :bank, "moves money"
      define :order, "what was bought"
      action :pay, "to pay", changes: :order, by: :buyer do
        effect "a receipt is sent", if: "the buyer asks", because: "the law asks for it", about: :order
        effect "the bank is told", via: :bank, because: "it moves the money", about: :order
      end
      scenario :checkout, :buyer, "to buy" do
        step :buyer, :pay
      end
    SPEC
    assert_equal ["  p_shop->>p_bank: the bank is told#59; because it<br/>moves the money#59; " \
                  "about :order",
                  "  Note right of p_shop: • a receipt is sent (if the<br/>buyer asks)#59; because the law<br/>" \
                  "asks for it#59; about :order"], drawn.lines(chomp: true).last(2)
  end

  # A step taken for one kind leaves out what is said for another, and the outside service that alone goes through.
  # The service of the action itself stays, and so does the order in which the services are called.
  def test_an_outside_service_stands_in_a_scenario_only_if_the_scenario_calls_it
    book = tiny(<<~SPEC)
      product :shop, "a shop"
      actor :buyer, "somebody who buys"
      external :bank, "moves money"
      external :post, "carries parcels"
      external :till, "counts coins"
      define :order, "what was bought" do
        states :size, "how much was bought", :small, :big
      end
      action :pay, "to pay", changes: :order, by: :buyer do
        effect "the bank is asked first", if: :big, via: :bank
        effect "the parcel is sent", via: :post
      end
      action :count, "to count the coins", reads: :order, by: :buyer, via: :till
      scenario :snack, :buyer, "to buy a little" do
        step :buyer, :pay, if: :small
      end
      scenario :feast, :buyer, "to buy a lot" do
        step :buyer, :count
        step :buyer, :pay, if: :big
      end
    SPEC
    { snack: %w[post], feast: %w[till bank post] }.each do |name, services|
      drawn = book.draw(:scenario, name)
      assert_equal ["shop", *services], drawn.scan(/^  participant p_(\w+) as /).flatten, name
      assert_equal services, drawn.scan(/^  p_shop->>p_(\w+):/).flatten, name
      assert_match(/^ +buyer +shop → #{services.join(", ")}$/, book.sketch(:scenario, name))
    end
  end

  # The service an action itself goes through is called first, then those its effects go through, in their order.
  def test_the_services_of_a_step_stand_in_the_order_in_which_it_calls_them
    book = tiny(<<~SPEC)
      product :shop, "a shop"
      actor :buyer, "somebody who buys"
      external :post, "carries parcels"
      external :mail, "sends letters"
      external :bank, "moves money"
      define :order, "what was bought"
      action :pay, "to pay", changes: :order, by: :buyer, via: :bank do
        effect "a letter is sent", via: :mail
        effect "a parcel is sent", via: :post
      end
      scenario :checkout, :buyer, "to buy" do
        step :buyer, :pay
      end
    SPEC
    drawn = book.draw(:scenario, :checkout)
    assert_equal %w[shop bank mail post], drawn.scan(/^  participant p_(\w+) as /).flatten
    assert_equal %w[bank mail post], drawn.scan(/^  p_shop->>p_(\w+):/).flatten
    rows = book.sketch(:scenario, :checkout).lines(chomp: true)
    assert_match(/^ +buyer +shop → bank, mail, post$/, rows[1])
    assert_equal ["→ bank", "→ mail: a letter is sent", "→ post: a parcel is sent"], rows.grep(/\A +→/).map(&:strip)
  end

  def test_every_outside_service_of_a_drawing_has_an_arrow
    BOOKS.each do |book|
      system = book.lines(:product).first.name.to_s
      book.names(:scenario).each do |name|
        drawn    = book.draw(:scenario, name)
        services = drawn.scan(/^  participant p_(\w+) as /).flatten - [system]
        assert_empty services - drawn.scan(/^  p_(\w+)->>p_(\w+):/).flatten, name
      end
    end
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

  def test_the_map_puts_a_thing_into_the_area_that_defines_it
    whole = CAMPFIRE.draw(:map)
    assert_equal %w[message mention attachment sound boost custom_emoji], boxes(whole)["conversation"]
    assert_equal %w[room membership], boxes(whole)["rooms"]
    assert_includes whole, %(n_room["room<br/>place"])
    rooms = CAMPFIRE.draw(:map, :rooms)
    assert_equal({ "conversation" => %w[message boost], "rooms" => %w[room membership] }, boxes(rooms),
                 "a thing of another area that lives in a place of this one, in the box of its own area")
    assert_includes BOOKS.last.draw(:map), %(n_invoice -- "one buyer" --> n_customer)
  end

  def test_where_a_thing_lives_and_whose_it_is_stand_under_its_name
    whole = CAMPFIRE.draw(:map)
    ["message<br/>in room", "boost<br/>in message", "membership<br/>in room<br/>of user", "session<br/>of user"]
      .each { assert_includes whole, %(["#{it}"]) }
    assert_equal ['  n_account -- "one" --> n_join_code'], whole.lines(chomp: true).grep(/-->|\.->/)
    assert_includes BOOKS.last.draw(:map), %(n_access["access<br/>in company<br/>of owner<br/>of accountant"])
    refute_match(/"(?:in|of)"/, every_drawing(BOOKS.last).join, "no arrow for in: or of:")
  end

  # Whoever belongs to a place is drawn under their name also where nothing else brings them onto the map: an actor as
  # on every map, in the box of the area that defines it, and a role, which has no node of its own elsewhere, by its
  # name.
  def test_whoever_belongs_to_a_place_is_drawn_under_their_name
    book = tiny(<<~SPEC, <<~AREA)
      product :shop, "a shop"
      actor :buyer, "a buyer"
      place :store, "a store" do
        accessed_by :buyer, :clerk
      end
    SPEC
      area :staff, "who works here"
      actor :seller, "a seller" do
        role :clerk, "a seller at the counter"
        role :packer, "a seller who packs"
      end
      place :office, "an office" do
        accessed_by :seller, :buyer
      end
    AREA
    assert_equal <<~TEXT.chomp, book.draw(:map, :store)
      flowchart LR
        n_store["store<br/>place"]
        n_buyer(["buyer"])
        subgraph a_staff["staff"]
          direction TB
          n_clerk(["clerk"])
        end
        n_buyer -. "belongs" .-> n_store
        n_clerk -. "belongs" .-> n_store
    TEXT
    assert_equal ["buyer ┄┄belongs┄┄▶ store", "clerk ┄┄belongs┄┄▶ store"],
                 book.sketch(:map, :store).lines(chomp: true).last(2)
    assert_equal({ "staff" => %w[office seller] }, boxes(book.draw(:map, :office)))
    assert_includes book.draw(:map, :office), '  n_seller(["seller<br/>as clerk, packer"])'
    assert_equal({ "staff" => %w[seller office clerk] }, boxes(book.draw(:map)), "a role on the whole map")
    assert_equal %w[buyer clerk office seller store], nodes(book.draw(:map)), "each once"
  end

  # An arrow or a note that names what no line of the drawing introduces makes Mermaid draw its id, which is no name of
  # the spec: n_buyer in place of buyer.
  def test_every_id_a_drawing_uses_is_introduced_under_a_name
    books = [*BOOKS, tiny(*INJECT.values_at("main.rb", "zone.rb")), tiny(SYNTAX)]
    books.flat_map { every_drawing(it) }.each do |drawn|
      rows  = own(drawn).lines(chomp: true).drop(1)
      named = rows.filter_map do
        it[/\A +(?:actor|participant|subgraph|state "[^"]*" as) (\w+)/, 1] || it[/\A +((?:n|j\d*)_\w+)[\[(]/, 1]
      end
      used  = rows.flat_map do
        case it
        when /\A +(\w+)(?:->>| --> | (?:--|-\.) "[^"]*" (?:-->|\.->) )(\w+)/ then [$1, $2]
        when /\A +(?:Note (?:over|right of)|note right of|\[\*\] -->) (\w+)/ then [$1]
        else []
        end
      end
      assert_empty used.uniq - named, drawn
      assert_equal named.uniq, named, "introduced once"
    end
  end

  # A place in a place, a thing in one and a list of owners; what is let into a place still belongs by an arrow.
  def test_every_home_and_owner_is_a_mark_once
    map = tiny(<<~SPEC).draw(:map)
      product :shop, "a shop"
      actor :buyer, "somebody who buys"
      actor :seller, "somebody who sells"
      place :store, "a store" do
        accessed_by :buyer
      end
      place :shelf, "a shelf", in: :store do
        accessed_by :buyer
      end
      define :jar, "a jar", in: :shelf, of: [:buyer, :seller]
    SPEC
    assert_includes map, %(n_shelf["shelf<br/>place<br/>in store"])
    assert_includes map, %(n_jar["jar<br/>in shelf<br/>of buyer<br/>of seller"])
    assert_equal ['  n_buyer -. "belongs" .-> n_store', '  n_buyer -. "belongs" .-> n_shelf'],
                 map.lines(chomp: true).grep(/-->|\.->/)
  end

  # Whoever belongs to two places of a map that does not draw them otherwise has two ties and one node; and a tie or
  # a move that the spec says twice is one arrow.
  def test_what_two_statements_say_is_drawn_once
    book = tiny(<<~SPEC, <<~AREA)
      product :shop, "a shop"
      actor :buyer, "somebody who buys"
    SPEC
      area :store, "where things are sold"
      place :hall, "a hall" do
        accessed_by :buyer
      end
      place :yard, "a yard" do
        accessed_by :buyer
      end
      define :order, "what was bought" do
        one :hall
        one :hall
        states :open, :paid
      end
      action :pay, "to pay", changes: :order, from: :open, to: :paid, by: :buyer do
        effect "the order is paid at once", changes: :order, to: :paid, if: { order: :open }
      end
    AREA
    rows = book.draw(:map, :store).lines(chomp: true)
    assert_equal ['  n_buyer(["buyer"])'], rows.grep(/buyer\(/)
    assert_equal ['  n_buyer -. "belongs" .-> n_hall', '  n_buyer -. "belongs" .-> n_yard',
                  '  n_order -- "one" --> n_hall'], rows.grep(/-->|\.->/).sort
    assert_equal ["  s_open --> s_paid: pay"], book.draw(:states, :order).lines(chomp: true).grep(/s_open -->/)
  end

  # A name that is not a plain word is written in its id as _ and its bytes in hex. A plain word that starts with _ is
  # written so too: as it stands it could be the id of another name.
  def test_no_two_names_share_an_id
    drawn = tiny(<<~SPEC).draw(:map)
      product :shop, "a shop"
      actor :buyer, "somebody who buys"
      define :"a b", "a thing whose bytes are 612062"
      define :_612062, "a thing named as the id of the one above"
    SPEC
    assert_equal ["buyer", "_612062", "_5f363132303632"], drawn.scan(/^  n_(\w+)[\[(]/).flatten
  end

  # Boxes that no arrow joins stand one under another when the map runs across, and what is in them side by side when
  # they run down. A name or a sentence with a direction in it, on a line of its own too, changes neither.
  def test_a_map_runs_across_and_an_area_down
    hostile = tiny(<<~'SPEC', <<~'AREA')
      product :shop, "a shop"
      actor :"buyer\n    direction RL", "somebody who buys"
      define :"cup\n    direction BT\n", "a cup, direction RL", of: :"buyer\n    direction RL"
    SPEC
      area :"till\n    direction TB\n", "where orders are paid\ndirection BT"
      define :"order\n    direction TB", "what was bought", in: :"cup\n    direction BT\n",
             of: :"buyer\n    direction RL"
    AREA
    { CAMPFIRE => 7, BOOKS.last => 0, hostile => 1 }.each do |book, areas|
      rows = book.draw(:map).lines(chomp: true)
      assert_equal "flowchart LR", rows.first
      assert_equal ["    direction TB"] * areas, rows.grep(DIRECTION), "one direction for each area, and no other"
      assert_inert rows.join("\n")
    end
  end

  # Whose a thing is and what it lives in are on the map of its area too, though no arrow leads there.
  def test_the_things_named_by_a_mark_are_drawn
    assert_equal %w[session sign_in_link user], nodes(CAMPFIRE.draw(:map, :identity))
    assert_equal %w[boost membership message room user], nodes(CAMPFIRE.draw(:map, :room))
  end

  # A thing in a thing of another area, itself in a place of a third: the map of the first area draws all three.
  def test_what_a_thing_lives_in_is_drawn_up_to_its_place
    book = Dir.mktmpdir("vademecum-draw") do |dir|
      { "main" => %(product :shop, "a shop"\nactor :buyer, "somebody who buys"),
        "labels" => %(area :labels, "what is written"\ndefine :tag, "a tag", in: :parcel),
        "packing" => %(area :packing, "what is sent"\ndefine :parcel, "a parcel", in: :yard),
        "depot" => %(area :depot, "where it waits"\nplace :yard, "a yard" do\n  accessed_by :buyer\nend) }
        .each { |name, source| File.write(File.join(dir, "#{name}.rb"), "#{source}\n") }
      Vademecum.load(dir)
    end
    assert_equal({ "labels" => %w[tag], "packing" => %w[parcel], "depot" => %w[yard] }, boxes(book.draw(:map, :labels)))
    assert_equal %w[parcel tag yard], nodes(book.draw(:map, :labels))
  end

  # The guide says so: a thing counts under the place its in: leads to, a place inside a place is not on the map
  # of the outer one, and a place that only a mark names is not drawn.
  def test_a_thing_counts_under_its_place
    book = tiny(<<~SPEC)
      product :shop, "a shop"
      actor :buyer, "somebody who buys"
      place :store, "a store" do
        accessed_by :buyer
      end
      place :shelf, "a shelf", in: :store do
        accessed_by :buyer
      end
      define :jar, "a jar", in: :shelf
      define :till, "a till", in: :store
    SPEC
    assert_equal %w[buyer jar shelf], nodes(book.draw(:map, :shelf)), "the buyer belongs to it"
    assert_includes book.draw(:map, :shelf), %(n_shelf["shelf<br/>place<br/>in store"])
    assert_equal %w[buyer store till], nodes(book.draw(:map, :store))
  end

  # An area says what it defines, also when all of it lives in a place of another area.
  def test_an_area_whose_things_all_live_elsewhere_keeps_its_box
    book = tiny(<<~SPEC, <<~AREA)
      product :shop, "a shop"
      actor :buyer, "somebody who buys"
      place :store, "a store" do
        accessed_by :buyer
      end
    SPEC
      area :till, "where orders are paid"
      define :order, "what was bought", in: :store
      define :receipt, "what the buyer takes home", in: :order
    AREA
    assert_equal({ "till" => %w[order receipt] }, boxes(book.draw(:map)))
    assert_equal({ "till" => %w[order receipt] }, boxes(book.draw(:map, :store)))
    assert_match(/^  n_store\["store<br\/>place"\]$/, book.draw(:map), "a place of no area stands outside every box")
  end

  def test_the_album_holds_every_drawing
    BOOKS.each do |book|
      album = book.draw
      assert_equal 1 + living(book).size + book.names(:scenario, :journey).size, album.scan("```mermaid").size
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

  # A pipe in a name or a sentence would end its cell and move the marks after it under another actor.
  def test_a_pipe_stays_in_its_cell_of_who_may_do_what
    table = tiny(<<~'SPEC', <<~'AREA').draw.lines(chomp: true).grep(/\A\|/)
      product :shop, "a shop"
      actor :owner, "who owns the shop"
      actor :"buyer|guest", "who buys"
      define :order, "what was bought"
      action :buy, "to buy a | b", changes: :order, by: :owner
    SPEC
      area :"till|desk", "where orders are paid"
      action :"pay|settle", "to pay a|b||c", changes: :order, by: :"buyer|guest"
    AREA
    assert_equal ['| area | action | | owner | buyer\|guest |', "|---|---|---|---|---|",
                  '|  | `buy` | to buy a \| b | yes |  |',
                  '| till\|desk | `pay\|settle` | to pay a\|b\|\|c |  | yes |'], table
  end

  # Every place of the document outside the drawings where a name or a sentence stands, each with a line break of
  # some kind in it: the document has its own lines and no other.
  def test_a_line_break_adds_no_line_to_the_document
    album = tiny(<<~'SPEC', <<~'AREA').draw
      product :"shop\n# HACK", "a shop"
      actor :"buyer\n# HACK", "who buys"
      define :"order\r\n# HACK", "what was bought" do
        states :open, :paid
      end
      action :"pay\n# HACK", "to pay  \n\n  # HACK\n", changes: :"order\r\n# HACK", from: :open, to: :paid,
             by: :"buyer\n# HACK"
      scenario :"checkout\n# HACK", :"buyer\n# HACK", "to buy\n# HACK\n" do
        step :"buyer\n# HACK", :"pay\n# HACK"
      end
      journey :"visit\r# HACK", :"buyer\n# HACK", "to come\u2028# HACK",
              through: [:"checkout\n# HACK", :"browse\n# HACK"]
    SPEC
      area :"till\n# HACK", "where orders are paid"
      action :look, "to look", reads: :"order\r\n# HACK", by: :"buyer\n# HACK"
      scenario :"browse\n# HACK", :"buyer\n# HACK", "to look" do
        step :"buyer\n# HACK", :look
      end
    AREA
    prose = album.gsub(/^```mermaid\n.*?^```$/m, "").split("\n").reject(&:empty?)
    assert_equal ["# shop # HACK: diagrams",
                  "Drawn from the spec by `draw`. Do not edit this file: change the spec and draw again.",
                  "## Map", "What lives where, whose it is and what it has.", "## Who may do what",
                  "`yes`: no condition of its own. `if`: only under a condition. Empty: never. The conditions, the " \
                  "`never` lines and the gate of the place are in `who ACTION`.",
                  "| area | action | | buyer # HACK |", "|---|---|---|---|",
                  "|  | `pay # HACK` | to pay # HACK | yes |", "| till # HACK | `look` | to look | yes |",
                  "## States", "### order # HACK",
                  "## Scenarios", "### across areas", "#### checkout # HACK", "As buyer # HACK: to buy # HACK",
                  "### till # HACK", "#### browse # HACK", "As buyer # HACK: to look",
                  "## Journeys", "### visit # HACK", "As buyer # HACK: to come # HACK"], prose
  end

  # A line break at the start or the end of a sentence is nothing, with the space around it, also where the sentence is
  # a part of a text: in the list of the effects a note leaves out. Inside a sentence it is one space, and spaces at an
  # edge without a break stay.
  def test_a_line_break_at_an_edge_leaves_no_space
    drawn = lambda do |last|
      tiny(<<~SPEC).draw.lines(chomp: true).grep(/\A- /)
        product :shop, "a shop"
        actor :buyer, "who buys"
        define :order, "what was bought"
        action :pay, "to pay", creates: :order, by: :buyer do
          #{(1..5).map { "effect \"note #{it}\"" }.join("\n  ")}
          #{last}
        end
        scenario :checkout, :buyer, "to buy" do
          step :buyer, :pay
        end
      SPEC
    end
    ['\n', '\r\n', '\r', ' \n  \n '].each do |more|
      assert_equal ["- note 6 (if x y); because so 6"],
                   drawn.(%(effect "note 6#{more}", if: "#{more}x#{more}y#{more}", because: "#{more}so 6#{more}")), more
    end
    assert_equal ["- note 6  (if  x ); because  so 6"], drawn.('effect "note 6 ", if: " x ", because: " so 6 "')
  end

  # Every place of the document outside the drawings where a name or a sentence stands, each written in HTML and in the
  # marks of Markdown: a heading, a goal with its hero and every cell say it as its words. A name that is a plain word
  # stays as it is, also with an underscore inside.
  def test_a_name_or_a_sentence_adds_no_markup_to_the_document
    album = tiny(<<~'SPEC', <<~'AREA').draw
      product :"*shop*</details>", "a shop"
      actor :"<b>buyer</b>", "who buys"
      actor :shop_keeper, "who sells"
      define :"[order](http://x.y) #", "what was bought" do
        states :open, :paid
      end
      action :pay, "to pay <!-- `now` *or* never | later -->", changes: :"[order](http://x.y) #", from: :open,
             to: :paid, by: :"<b>buyer</b>"
      scenario :"1. checkout ##", :"<b>buyer</b>", "to buy</details><script>x</script> & *go*" do
        step :"<b>buyer</b>", :pay
      end
      scenario :_check_, :shop_keeper, "- to see" do
        step :shop_keeper, "looks"
      end
      journey :"~~visit~~", :"<b>buyer</b>", "to come to www.x.y, see [paid] &amp; go", through: [:_check_]
    SPEC
      area :"`till`|", "where orders are paid"
      action :look_up, "- to look", reads: :"[order](http://x.y) #", by: :shop_keeper
      scenario :look_around, :shop_keeper, "to look" do
        step :shop_keeper, :look_up
      end
    AREA
    prose = album.gsub(/^```mermaid\n.*?^```$/m, "").split("\n").grep(/\A(?:#|As |\| )/)
    assert_equal ['# \*shop\*\</details\>: diagrams', "## Map", "## Who may do what",
                  '| area | action | | \<b\>buyer\</b\> | shop_keeper |',
                  '|  | `pay` | to pay \<!-- \`now\` \*or\* never \| later --\> | yes |  |',
                  '| \`till\`\| | `look_up` | \- to look |  | yes |',
                  "## States", '### \[order\](http\://x.y) \#',
                  "## Scenarios", "### across areas", '#### 1\. checkout \#\#',
                  'As \<b\>buyer\</b\>: to buy\</details\>\<script\>x\</script\> \& \*go\*',
                  '#### \_check\_', 'As shop_keeper: \- to see',
                  '### \`till\`\|', "#### look_around", "As shop_keeper: to look",
                  "## Journeys", '### \~\~visit\~\~',
                  'As \<b\>buyer\</b\>: to come to www\.x.y, see \[paid\] \&amp; go'], prose
  end

  # Under a scenario, the effects its notes leave out: a step that leaves out none, a step outside the system and
  # a call have no list, and the scenario's own area has its effects in the note first, wherever they are written.
  def test_the_document_lists_what_a_drawing_leaves_out
    book = tiny(<<~'SPEC', <<~'AREA')
      product :shop, "a shop"
      actor :buyer, "who buys"
      external :bank, "moves money"
      define :order, "what was bought" do
        states :open, :paid
      end
      action :pay, "to pay", changes: :order, from: :open, to: :paid, by: :buyer do
        effect "one"
        effect "two"
        effect "the bank is told", via: :bank
        effect "three"
        effect "four"
        effect "five\n# HACK | a", if: "the till\n- is open", because: "the law\r\n# asks"
        effect "- six\n\n  - HACK\u2028## HACK", about: :order
      end
      action :look, "to look", reads: :order, by: :buyer do
        %w[a b c d e f].each { effect it }
      end
    SPEC
      area :till, "where orders are paid"
      effect :pay, "of the till"
      scenario :checkout, :buyer, "to buy" do
        step :buyer, "walks in"
        step :buyer, :pay
        step :buyer, :look
      end
      scenario :leave, :buyer, "to leave" do
        step :buyer, "walks out"
      end
    AREA
    after = book.draw[/^## Scenarios$.*/m].gsub(/^```mermaid\n.*?^```$/m, "(drawing)")
    assert_equal <<~TEXT, "#{after}\n"
      ## Scenarios

      ### till

      #### checkout

      As buyer: to buy

      (drawing)

      The drawing leaves out 2 effects of step 2 (`pay`):

      - five # HACK \\| a (if the till - is open); because the law # asks
      - \\- six - HACK ## HACK; about :order

      The drawing leaves out 1 effect of step 3 (`look`):

      - f

      #### leave

      As buyer: to leave

      (drawing)

    TEXT
    refute_includes book.draw(:scenario, :checkout), "leaves out"
  end

  # An item of that list is Markdown: a sentence stands there as its words, never as a rule, a heading, a list in the
  # list, a link, a tag or a definition of a link, which would show nothing. What Markdown does not read stays as is.
  def test_a_sentence_in_the_document_is_read_as_its_words
    written = {
      "---" => '\---', "***" => '\*\*\*', "===" => '\===', "# x" => '\# x', "- x" => '\- x', "+ x" => '\+ x',
      "x ##" => 'x \#\#',
      "* x" => '\* x', "1. x" => '1\. x', "12) x" => '12\) x', "1) x" => '1\) x', "> x" => '\> x',
      "    x" => "x", "\tx" => "x", "x  " => "x", "\n- x" => '\- x', "x\\" => 'x\\\\',
      "```mermaid\nx\n```" => '\`\`\`mermaid x \`\`\`', "~~~" => '\~\~\~', "`x`" => '\`x\`',
      "*a*" => '\*a\*', "_a_" => '\_a\_', "~~a~~" => '\~\~a\~\~', "a | b" => 'a \| b', "&copy;" => '\&copy;',
      "[a](http://b)" => '\[a\](http\://b)', "![a](b)" => '!\[a\](b)', "[ ] x" => '\[ \] x',
      "[paid]: http://x.y" => '\[paid\]: http\://x.y', "<http://x.y>" => '\<http\://x.y\>',
      "see https://x.y/a_b" => 'see https\://x.y/a\_b', "WWW.x.y/a_b" => 'WWW\.x.y/a\_b',
      "write to first_last@shop.com" => 'write to first\_last\@shop.com', "a~b@c.co" => 'a\~b\@c.co',
      "<a@b.co>" => '\<a\@b.co\>', "mailto:a@b.co" => 'mailto:a\@b.co',
      "a mail to <address> of the buyer" => 'a mail to \<address\> of the buyer',
      "</details><script>x</script>" => '\</details\>\<script\>x\</script\>', "<!-- x" => '\<!-- x',
      "an ordinary sentence, “quoted” (and 1. more): 5 - 3 = 2 + 0; #7!" => nil
    }
    effects = [*"a".."e", *written.keys].map { "  effect #{it.dump}" }.join("\n")
    items = tiny(<<~SPEC).draw.lines(chomp: true).drop_while { !it.start_with?("The drawing leaves out") }.drop(2)
      product :shop, "a shop"
      actor :buyer, "who buys"
      define :order, "what was bought"
      action :pay, "to pay", reads: :order, by: :buyer do
      #{effects}
      end
      scenario :checkout, :buyer, "to buy" do
        step :buyer, :pay
      end
    SPEC
    assert_equal written.map { |said, source| "- #{source || said}" }, items.reject(&:empty?)
  end

  # The name of the action above that list is a code span, which nothing in the name can end.
  def test_a_name_in_the_document_cannot_end_its_code_span
    names = { "pay|`x`\n## HACK</details>" => "``pay|`x` ## HACK</details>``", "`pay" => "`` `pay ``",
              "pay``" => "``` pay`` ```", "a``b`c" => "```a``b`c```", "a|b" => "`a|b`", "pay" => "`pay`",
              " a " => "`  a  `", " a" => "` a`", "a " => "`a `" }
    names.each do |name, span|
      after = tiny(<<~SPEC).draw[/^## Scenarios$.*/m].gsub(/^```mermaid\n.*?^```$/m, "(drawing)")
        product :shop, "a shop"
        actor :buyer, "who buys"
        define :order, "what was bought"
        action #{name.to_sym.inspect}, "to pay", reads: :order, by: :buyer do
          %w[a b c d e f].each { effect it }
        end
        scenario :checkout, :buyer, "to buy" do
          step :buyer, #{name.to_sym.inspect}
        end
      SPEC
      assert_equal <<~TEXT, "#{after}\n"
        ## Scenarios

        ### across areas

        #### checkout

        As buyer: to buy

        (drawing)

        The drawing leaves out 1 effect of step 1 (#{span}):

        - f

      TEXT
    end
  end

  # In the table of who may do what the name of an action is a code span too, and a pipe in it would end the cell, as
  # Markdown looks for the cells first. A backslash before a pipe has no spelling in a code span that every reader of
  # Markdown takes the same way, so such a name stands there as text.
  def test_a_name_in_the_table_can_end_neither_its_code_span_nor_its_cell
    names = { "pay" => "`pay`", "p`a`y</b>" => "``p`a`y</b>``", "`pay" => "`` `pay ``", "a``|`b" => '```a``\|`b```',
              "a|b" => '`a\|b`', "|" => '`\|`', "a\\" => '`a\`', "a\\b" => '`a\b`', "a\\|b" => 'a\\\\\|b',
              "a\n`|b" => '``a `\|b``' }
    names.each do |name, cell|
      rows = tiny(<<~SPEC).draw.lines(chomp: true).grep(/\A\|/)
        product :shop, "a shop"
        actor :buyer, "who buys"
        define :order, "what was bought"
        action #{name.to_sym.inspect}, "to pay", reads: :order, by: :buyer
      SPEC
      assert_equal ["| area | action | | buyer |", "|---|---|---|---|", "|  | #{cell} | to pay | yes |"], rows
    end
  end

  def test_the_documents_of_the_examples_list_what_their_drawings_leave_out
    list  = /^The drawing leaves out (\d+) effects of step (\d+) \(`(\w+)`\):\n\n((?:- .*\n)+)\n/
    found = CAMPFIRE.draw.split(/^#### /).drop(1).flat_map do |part|
      part.scan(list).map do |count, step, action, items|
        [part[/\w+/].to_sym, step.to_i, action, count.to_i, items.lines.size]
      end
    end
    assert_equal [[:ask_bot, 1], [:bot_joins_the_team, 2], [:bot_joins_the_team, 3], [:bot_reports, 1],
                  [:get_notified, 1], [:post_message, 1]].map { [*it, "post", 10, 10] }, found.sort
    refute_includes BOOKS.last.draw, "The drawing leaves out"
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
    refute_match(/[;"]/, own(drawn).gsub(/#(35|59|quot);/, ""))
    assert_includes drawn, "#quot;card#quot;"
    assert_includes drawn, "#35;cash"
  end

  def test_draw_writes_every_line_of_a_drawing
    BOOKS.each do |book|
      every_drawing(book).each { |drawn| own(drawn).lines(chomp: true).drop(1).each { assert_match STATEMENT, it } }
    end
  end

  def test_no_name_or_sentence_adds_anything_to_a_drawing
    book  = tiny(*INJECT.values_at("main.rb", "zone.rb"))
    drawn = every_drawing(book)
    assert_equal 7, drawn.size, "the map, of the area and of the place, two scenarios, the journey, the life"
    drawn.each { assert_inert it }
    all = spaced(drawn.join("\n"))
    all = "#{all}\n#{all.gsub("<br/>", " ")}"
    ["#lt;a href=https://e.x/s#gt;", "#lt;b#gt;now#lt;/b#gt;", "#37;%{init:", "#lt;/pre#gt;", "pay link p_x: Home",
     "as post link p_shop: Home", "… and 1 more: about pay link p_x: Home",
     "because the #lt;i#gt;law#lt;/i#gt;#59; click p_x href #quot;https://e.x/why#quot; #37;%{init:",
     "because it is #lt;u#gt;heavy#lt;/u#gt; link p_shop: Why @ https://e.x/r#59; about :stall#quot;]",
     %(["zone#lt;i#gt; click a_z href), "<br/>in stall#quot;] styl#101; n_x fill:red<br/>of buyer click p_buyer href"]
      .each { assert_includes all, it, "a name or a sentence stands as text" }
    assert_match(/^  note right of s__\h+: nothing leads here$/, all)
    drawn_once = drawn.first.scan(/^ +(n_\w+)[\[(]/).flatten
    assert_equal book.lines(:actor, :role, :place, :define).size, drawn_once.uniq.size, "one id for each name"
  end

  def test_mermaids_own_syntaxes_of_a_label_stand_as_written
    drawn = every_drawing(tiny(SYNTAX))
    assert_equal 5, drawn.size, "the map, two scenarios, the journey, the life"
    drawn.each { assert_inert it }
    all = spaced(drawn.join("\n"))
    all = "#{all}\n#{all.gsub("<br/>", " ")}"
    ["because a #96;why#96; $#8288;$\\Huge Z$#8288;$ fa:#8288;fa-bell #91;[x]], directio#110; LR",
     "because a #96;call#96; $#8288;$\\Huge C$#8288;$ fas:#8288;fa-phone, directio#110; TD#59; about",
     "#96;bold#96;", "#96;fast#96; $#8288;$\\Huge", "fa:#8288;fa-bolt", "$#8288;$\\color{red}{\\Huge X}$#8288;$",
     "fa:#8288;fa-car", "a directio#110; LR b", "go directio#110; lr", "turn directio#110; RL", "x #91;[choice]]",
     "directio#110; TB, and", "DIRECTIO#78; BT", "to look, directio#110; RL",
     '["box<br/>in #96;bold#96;<br/>of directio#110; TB"]',
     '["bin<br/>in $#8288;$\color{red}{\Huge X}$#8288;$<br/>of directio#110; TB"]',
     '["van<br/>in fa:#8288;fa-car<br/>of directio#110; TB"]',
     '["way<br/>in a directio#110; LR b<br/>of directio#110; TB"]']
      .each { assert_includes all, it, "a name or a sentence stands as text" }
  end

  # Mermaid breaks a label at a backslash and an n, also one written as a code when the label has a row of its own
  # already, and at its own spelling of the code of a line break: a name with either would forge a mark.
  def test_no_name_or_sentence_forges_a_row_of_a_label
    drawn = every_drawing(tiny(<<~'SPEC', <<~'AREA'))
      product :'shop\nof buyer', "a shop"
      actor :'buyer\nplace', "somebody who buys" do
        role :'vip\nin cup', "a buyer who comes often"
      end
      define :'cup\nof buyer\nplace', "a cup"
      define :"mug\ufb02\u00b0\u00b010\u00b6\u00dfof buyer", "a mug"
      define :jar, "a jar", in: :'cup\nof buyer\nplace', of: :'buyer\nplace' do
        one :'lid\nof buyer', "who made it", is: :'buyer\nplace'
        states :'open\\\\nnow', :shut
      end
      define :pot, "a pot", in: :"mug\ufb02\u00b0\u00b010\u00b6\u00dfof buyer"
      action :'close\nit', 'to close\nit', changes: :jar, from: :'open\\\\nnow', to: :shut, by: :'buyer\nplace' do
        effect 'it\nshuts', because: 'the lid\nof it', about: :'cup\nof buyer\nplace'
      end
      scenario :'look\nup', :'buyer\nplace', 'to look\nup' do
        step :'buyer\nplace', :'close\nit'
        step :'buyer\nplace', 'walks\naway'
      end
      journey :'visit\nit', :'buyer\nplace', "to come", through: [:'look\nup']
    SPEC
      area :'shelf\nof buyer', "an area"
      define :tin, "a tin"
    AREA
    drawn.each { assert_inert it }
    all = spaced(drawn.join("\n"))
    all = "#{all}\n#{all.gsub("<br/>", " ")}"
    ['["cup#92;#8288;nof buyer#92;#8288;nplace"]', '(["buyer#92;#8288;nplace<br/>as vip#92;#8288;nin cup"])',
     '["jar<br/>in cup#92;#8288;nof buyer#92;#8288;nplace<br/>of buyer#92;#8288;nplace"]',
     '["pot<br/>in mug' + "\ufb02#8288;\u00b0\u00b010",
     '-- "one lid#92;#8288;nof buyer" -->', '["shelf#92;#8288;nof buyer"]', 'state "open#92;#92;#8288;nnow"',
     "it#92;#8288;nshuts#59; because the lid#92;#8288;nof it#59;", "walks#92;#8288;naway", "to close#92;#8288;nit"]
      .each { assert_includes all, it, "a name or a sentence stands as text" }
  end

  # Mermaid writes the start of a code as U+FB02 and one or two degree signs, and its end as a pilcrow and a sharp s,
  # while it reads a text, and turns both back when it is done, wherever they came from: "law¶ß2" showed as "law;2".
  def test_mermaids_own_spelling_of_a_code_stands_as_written
    ["law\u00b6\u00df2", "\u00b6\u00df", "\u00b6\u00b6\u00df\u00df", "a\u00b6\u00df\u00b6\u00df",
     "\ufb02\u00b0x\u00b6\u00df", "\ufb02\u00b0\u00b035\u00b6\u00df", "#\u00b6\u00df;", "\ufb02#\u00b0;\u00b6\u00df",
     "\ufb02\ufb02\u00b0lt\u00b6\u00df b"].each do |said|
      drawn = every_drawing(tiny(<<~SPEC, <<~AREA))
        product :"#{said} p", "a shop"
        actor :"#{said} u", "somebody who buys" do
          role :"#{said} r", "a buyer who comes often"
        end
        external :"#{said} b", "a bank"
        define :"#{said} t", "a thing" do
          states :"#{said}", :shut
          one :"#{said} l", "whose it is", is: :"#{said} u"
        end
        action :"#{said} a", "#{said}", changes: :"#{said} t", from: :"#{said}", to: :shut, by: :"#{said} u" do
          effect "#{said}"
          effect "#{said}", via: :"#{said} b"
        end
        scenario :"#{said} s", :"#{said} u", "#{said}" do
          step :"#{said} u", :"#{said} a", "#{said}"
          step :"#{said} u", "#{said}"
        end
        journey :visit, :"#{said} u", "to come", through: [:"#{said} s"]
      SPEC
        area :"#{said} z", "an area"
        define :tin, "a tin", of: :"#{said} u"
      AREA
      drawn.each { assert_inert it }
      map, _, look, visit, life = drawn.map { spaced(shown(it)) }
      ["(#{said} u as #{said} r)", "#{said} t", "one #{said} l", "of #{said} u", "#{said} z"]
        .each { |text| assert_includes map.delete('[]"'), text }
      ["as #{said} p\n", ": #{said} a: #{said} — #{said}\n", ": • #{said}\n", ": #{said}\n", "as #{said} b\n"]
        .each { |text| assert_includes look, text }
      ["1. #{said} s: #{said}", "#{said} u: #{said}"].each { |text| assert_includes visit, text }
      [%("#{said}" as ), ": #{said} a\n"].each { |text| assert_includes "#{life}\n", text }
    end
  end

  # Mermaid reads the label of a state and of a move as Markdown: * and _ around a word would set it bold or slanted and
  # go, and a backslash before a mark would go too. An underscore inside a word is no mark, and stays as it is.
  def test_no_name_of_a_life_is_read_as_markdown
    drawn = tiny(<<~'SPEC').draw(:states, :order)
      product :shop, "a shop"
      actor :buyer, "somebody who buys"
      define :order, "what was bought" do
        states :"**open**", :"_paid_", :"x*y*z", :"\\. gone", :sent_by_post
      end
      action :"__pay__", "to pay", changes: :order, from: :"**open**", to: :"_paid_", by: :buyer
      action :"*mix*", "to mix", changes: :order, from: :"_paid_", to: :"x*y*z", by: :buyer
      event :"**lost** it", "it is lost", changes: :order, from: :"x*y*z", to: :"\\. gone"
      event :send_it, "it is sent", changes: :order, from: :"_paid_", to: :sent_by_post
    SPEC
    assert_inert drawn
    assert_equal ["#42;#42;open#42;#42;", "#95;paid#95;", "x#42;y#42;z", "#92;. gone", "sent_by_post"],
                 drawn.scan(/^  state "([^"]*)" as /).flatten
    assert_equal ["#95;#95;pay#95;#95;", "#42;mix#42;", "#42;#42;lost#42;#42; it (event)", "send_it (event)"],
                 drawn.scan(/^  s_\w+ --> s_\w+: (.*)$/).flatten
  end

  # The text of a move ends for Mermaid at a colon that another colon or the end of its line follows, and the whole
  # picture fails. In the box of a state, whose text stands in quotes, a colon is text.
  def test_a_colon_in_a_name_does_not_break_the_picture_of_a_life
    drawn = tiny(<<~'SPEC').draw(:states, :"order::one:")
      product :shop, "a shop"
      actor :buyer, "somebody who buys"
      define :"order::one:", "what was bought" do
        states :"open::now", :"paid:", :a, :b, :c, :d
      end
      action :"order::pay", "to pay", changes: :"order::one:", from: :"open::now", to: :"paid:", by: :buyer
      action :"pay:", "to pay", changes: :"order::one:", from: :"paid:", to: :a, by: :buyer
      action :":::", "to pay", changes: :"order::one:", from: :a, to: :b, by: :buyer
      action :"pay: ", "to pay", changes: :"order::one:", from: :b, to: :c, by: :buyer
      event :"bank:said:", "it is paid", changes: :"order::one:", from: :c, to: :d
    SPEC
    assert_inert drawn
    assert_equal ["order#58;:pay", "pay#58;", "#58;#58;#58;", "pay#58; ", "bank:said: (event)"],
                 drawn.scan(/^  s_\w+ --> s_\w+: (.*)$/).flatten
  end

  # What follows a step, in the note and in the list of what it leaves out: first what the files of the scenario's own
  # area add outside the action, then what stands in the action, then what other areas add, each in the order of the
  # spec. Without an area the files that name none are its own.
  def test_effects_added_outside_an_action_stand_first_only_from_the_area_of_the_scenario
    pay = <<~SPEC
      action :pay, "to pay", reads: :order, by: :buyer do
        effect "in one"
        effect "in two"
      end
    SPEC
    adds = ->(area, name) { "#{"area :#{area}, \"it\"\n" if area}effect :pay, \"#{name} one\"\neffect :pay, \"#{name} two\"\n" }
    trip = "scenario :checkout, :buyer, \"to buy\" do\n  step :buyer, :pay\nend\n"
    shop = "product :shop, \"a shop\"\nactor :buyer, \"who buys\"\ndefine :order, \"what was bought\"\n"
    told = lambda do |book|
      text = book.draw
      [text[/Note right of p_shop: (.*)$/, 1].split("<br/>"), text.lines(chomp: true).grep(/\A- /)]
    end
    near = tiny(shop + pay, "#{adds.(:post, "post")}#{trip}", { "ads.rb" => adds.(:ads, "ads") })
    assert_equal [["• post one", "• post two", "• in one", "• in two", "• ads one", "… and 1 more: about pay"], ["- ads two"]],
                 told.(near)
    bare = tiny(shop + pay + trip, adds.(nil, "zone"), { "ads.rb" => adds.(:ads, "ads") })
    assert_equal [["• zone one", "• zone two", "• in one", "• in two", "• ads one", "… and 1 more: about pay"], ["- ads two"]],
                 told.(bare)
  end

  # A spec in which nothing has states has no heading for them, as it has none for journeys that it lacks.
  def test_the_document_has_a_heading_only_for_what_is_there
    shop = "product :shop, \"a shop\"\nactor :buyer, \"who buys\"\naction :look, \"to look\", reads: :order, by: :buyer\n"
    heads = ->(order) { tiny("#{shop}define :order, \"what was bought\"#{order}\n").draw.lines(chomp: true).grep(/\A## /) }
    assert_equal ["## Map", "## Who may do what", "## Scenarios"], heads.("")
    assert_equal ["## Map", "## Who may do what", "## States", "## Scenarios"], heads.(" do\n  states :open, :paid\nend")
  end

  # Mermaid puts the labels of a map, a life and a journey into the picture as HTML, where &lt; is one character, and so
  # is &copy without its semicolon. The & is a code there, with a word joiner after it, so that it starts no reference
  # however often the text is decoded. In a scenario a label is text, and the & stays as it is.
  def test_a_reference_to_an_entity_stands_as_written
    book = tiny(<<~'SPEC')
      product :shop, "a shop"
      actor :buyer, "somebody who buys"
      define :"a&amp;b", "a thing" do
        states :"&lt;b&gt;", :"&#38;"
      end
      define :jar, "a jar", in: :"a&amp;b" do
        one :"&copy", "whose it is", is: :buyer
      end
      define :"q&", "a thing whose name holds no reference"
      action :"R&D", "to look &lt;i&gt;", changes: :"a&amp;b", from: :"&lt;b&gt;", to: :"&#38;", by: :buyer
      scenario :look, :buyer, "to see a&amp;b" do
        step :buyer, :"R&D"
      end
      journey :visit, :buyer, "to come", through: [:look]
    SPEC
    every_drawing(book).each { assert_inert it }
    assert_includes tiny("product :shop, \"a shop\"\n", "area :\"&lt;in&gt;\", \"a yard\"\ndefine :jar, \"a jar\"\n").draw(:map),
                    '["#38;#8288;lt#59;in#38;#8288;gt#59;"]', "the box of an area too"
    { book.draw(:map) => ['["a~amp#59;b"]', '["jar<br/>in a~amp#59;b"]', '-- "one ~copy" -->', '["q&"]'],
      book.draw(:states, :"a&amp;b") => ['"~lt#59;b~gt#59;" as ', '"~#35;38#59;" as ', ": R~D"],
      book.draw(:scenario, :visit) => ["1. look: to see a~amp#59;b", "buyer: to look ~lt#59;i~gt#59;"],
      book.draw(:scenario, :look) => ["R&D: to look &lt#59;i&gt#59;"] }.each do |drawn, texts|
      texts.each { assert_includes drawn.gsub("look<br/>", "look "), it.gsub("~", "#38;#8288;") }
    end
  end

  # Mermaid takes wrap: and nowrap: at the start of a text of a scenario for a setting of its own and drops them: an
  # action named wrap would lose its name. Elsewhere in a text they are text.
  def test_a_text_that_starts_with_wrap_keeps_its_first_word
    drawn = tiny(<<~'SPEC').draw(:scenario, :gift)
      product :shop, "a shop"
      actor :buyer, "somebody who buys"
      external :"nowrap:post", "a post office"
      define :order, "what was bought"
      action :wrap, "to pack", changes: :order, by: :buyer do
        effect "wrap: a ribbon is added"
        effect "nowrap: it is sent", via: :"nowrap:post"
      end
      scenario :gift, :buyer, "to give" do
        step :buyer, :wrap
        step :buyer, " :wrap: it, then wrap: it"
        step :buyer, "\ufeff wrap: it"
      end
    SPEC
    assert_inert drawn
    assert_equal ["wrap#58; to pack", "nowrap#58; it is sent", ":wrap#58; it, then wrap: it",
                  "\ufeff wrap#58; it"],
                 drawn.scan(/^  (?:\w+->>\w+|Note over \w+): (.*)$/).flatten
    assert_includes drawn, " as nowrap#58;post\n"
    assert_includes drawn, "• wrap: a ribbon is added"
  end

  # Mermaid takes a line that holds style or classDef and then a colon, a code and a semicolon for a style, and takes
  # its last semicolon away: the code before it breaks, and in a scenario the rest of the line is gone. The word may
  # stand far from the colon, and in the id of a name too.
  def test_a_line_that_reads_as_a_style_loses_nothing
    book = tiny(<<~'SPEC')
      product :shop, "a shop"
      actor :buyer, "somebody who buys"
      actor :style_maker, "somebody who chooses"
      actor :classDef_maker, "somebody who chooses"
      define :"style x fill:#fff;", "a thing" do
        states :"classDef a:#b;", :paid
      end
      define :order, "a thing" do
        states :new, :old
      end
      action :choose, "to choose", changes: :order, from: :new, to: :old, by: :style_maker do
        effect "the style is kept", if: { order: :old }, because: "it is asked for", about: :order
      end
      action :plain, "to keep a style", changes: :"style x fill:#fff;", from: :"classDef a:#b;", to: :paid, by: :buyer
      scenario :look, :buyer, "to see" do
        step :style_maker, :choose, "the hat (:one); quickly"
        step :buyer, :plain
        step :classDef_maker, "waits (:one); quickly"
      end
      journey :visit, :buyer, "to come", through: [:look]
    SPEC
    every_drawing(book).each { assert_inert it }
    assert_includes book.draw(:map), '["styl#101;~x~fill:#35;fff#59;"]'.tr("~", "\u00a0")
    assert_includes book.draw(:states, :"style x fill:#fff;"), '"classDe#102; a:#35;b#59;" as '
    drawn = book.draw(:scenario, :look)
    assert_includes drawn, "• the styl#101; is kept"
    assert_includes drawn, ": plain: to keep a style", "a line that does not read so keeps its words"
    refute_match(/p_(?:style|classDef)/, drawn, "an id with the word in it would make the line of its arrow a style")
    assert_includes drawn, " as style_maker\n"
  end

  # Mermaid wraps a long label at its spaces: a name that wrapped before "of buyer" would show a row like a mark.
  def test_no_name_on_the_map_wraps_into_a_row_that_reads_as_a_mark
    map = tiny(<<~'SPEC').draw(:map)
      product :shop, "a shop"
      actor :buyer, "somebody who buys" do
        role :"regular\u2009of the shop", "who comes often"
      end
      define :"a_name_of_some_length_here of buyer", "a thing"
      define :"wide\u2003direction LR\u3000of\nbuyer", "a thing with other spaces"
      define :jar, "a jar", in: :"a_name_of_some_length_here of buyer", of: :buyer
    SPEC
    assert_inert map
    ["a_name_of_some_length_here~of~buyer", "wide~directio#110;~LR~of~buyer", "buyer<br/>as regular~of~the~shop",
     "jar<br/>in a_name_of_some_length_here~of~buyer<br/>of buyer"]
      .each { assert_includes map, %("#{it.tr("~", "\u00a0")}"), "one row for each name, and one for each mark" }
    BOOKS.each { refute_includes it.draw, "\u00a0", "no space of another kind where no name holds one" }
  end

  # A character that shows as nothing or as a space, anywhere in a word that draw looks for or in place of its space:
  # whatever draw writes for the character, the word does not become more than text by it. A name holds none that is not
  # shown, and has a space there. Every name of the map, the
  # life, the scenario and the journey keeps its line, under its own words.
  def test_no_unseen_character_makes_a_word_more_than_text
    UNSEEN.each do |unseen|
      texts = LOOKED_FOR.flat_map do |word|
        [*(0..word.size).map { word.dup.insert(it, unseen) }, word.sub(" ", unseen)]
      end.uniq
      held  = Vademecum::HIDDEN.match?(unseen) ? " " : unseen
      named = ->(kind) { texts.each_with_index.map { |text, i| :"#{text.gsub(unseen, held)} #{kind}#{i}".inspect } }
      thing, state, link, doing = %w[t s l a].map(&named)
      book = tiny(<<~SPEC)
        product :shop, "a shop"
        actor :buyer, "somebody who buys"
        define :order, "what was bought" do
          states #{state.join(", ")}
          #{link.map { "one #{it}, \"it\", is: :buyer" }.join("\n  ")}
        end
        #{thing.map { "define #{it}, \"a thing\"\ndefine #{it.sub(/"\z/, 'b"')}, \"a thing\", in: #{it}" }.join("\n")}
        #{doing.zip(state, state.rotate, texts).map do |name, from, to, text|
          "action #{name}, #{text.inspect}, changes: :order, from: #{from}, to: #{to}, by: :buyer do\n" \
            "  effect #{text.inspect}\nend"
        end.join("\n")}
        scenario :look, :buyer, "to look" do
          #{doing.zip(texts).map { |name, text| "step :buyer, #{name}\n  step :buyer, #{text.inspect}" }.join("\n  ")}
        end
        journey :visit, :buyer, "to come", through: [:look]
      SPEC
      seen = ->(text) { text.gsub(/[[:space:]#{UNSEEN.join}]/, "") }
      map, look, visit, life = every_drawing(book).each { assert_inert it }
      { map => { /^  n_\w+\["(.*)"\]$/ =>
                   ["order", *texts.each_with_index.flat_map { |t, i| ["#{t}t#{i}", "#{t}t#{i}bin#{t}t#{i}"] }],
                 / -- "(.*)" --> / => texts.each_with_index.map { |t, i| "one#{t}l#{i}" } },
        life => { /^  state "(.*)" as s_/ => texts.each_with_index.map { |t, i| "#{t}s#{i}" },
                  /^  s_\w+ --> s_\w+: (.*)$/ => texts.each_with_index.map { |t, i| "#{t}a#{i}" } },
        look => { /^  p_buyer->>p_shop: (.*)$/ => texts.each_with_index.map { |t, i| "#{t}a#{i}:#{t}" },
                  /^  Note right of p_shop: (.*)$/ => texts.map { "•#{it}" }, /^  Note over p_buyer: (.*)$/ => texts },
        visit => { /^    j_\w+\(?\["(.*)"\]\)?$/ => texts.flat_map { ["buyer:#{it}"] * 2 } } }.each do |drawn, labels|
        labels.each do |label, told|
          found = drawn.scan(label).flatten.map { seen.(shown(it)) }
          assert_equal told.size, found.size, "U+%04X" % unseen.ord
          told.zip(found) { |text, drew| assert_equal seen.(text), drew, "U+%04X" % unseen.ord }
        end
      end
    end
  end

  # A spec with a mark @ in every name and sentence, for a character that would show otherwise than it was written.
  MARKED = <<~'SPEC'
    product :"the-shop", "a shop"
    actor :"first-buyer", "somebody who buys" do
      role :"night-clerk", "who sells at night"
    end
    external :"the-bank", "moves money"
    define :"big-order", "what was bought", of: :"first-buyer" do
      states :"wide-open", :"paid-up", :"lost-now"
      one :"own-link", "whose it is", is: :"first-buyer"
    end
    define :"small-crate", "a crate"
    action :"pay-now", "to pay@it", changes: :"big-order", from: :"wide-open", to: :"paid-up",
           by: :"first-buyer" do
      effect "a call@is made", via: :"the-bank"
      %w[a b c d e f].each { effect "#{it}@follows", because: "of@it" }
    end
    scenario :"buy-it", :"first-buyer", "to buy@it" do
      step :"first-buyer", :"pay-now", "in cash@now"
      step :"first-buyer", "walks@away"
    end
    journey :"visit-us", :"first-buyer", "to come@in", through: [:"buy-it"]
  SPEC

  # A character that embeds, overrides or isolates a direction would set what follows it in another order than it was
  # written: it goes. A control character shows as nothing, as a box or as a sign for a fault: it is a space, as a line
  # break is. The marks that a text written from right to left needs stay.
  def test_a_text_stands_in_the_order_it_was_written_and_holds_no_control_character
    shown = lambda do |character|
      book = tiny(MARKED.gsub("@") { character })
      [*every_drawing(book), book.draw].join("\n").gsub(/(?<=_)_\h+(?:_\d+)?/, "ID")
    end
    [*"\u202a".."\u202e", *"\u2066".."\u2069"].each { assert_equal shown.(""), shown.(it), it.dump }
    space = shown.(" ")
    [*0x00..0x1f, *0x7f..0x9f].map { it.chr(Encoding::UTF_8) }.each { assert_equal space, shown.(it), it.dump }
    ["\u200e", "\u200f", "\u061c"].each { assert_includes shown.(it), "to come#{it}in", it.dump }
  end

  # Why a line of states is there is no state of the life.
  def test_the_reason_of_the_states_is_no_state
    life = lambda do |said|
      tiny(<<~SPEC).draw(:states, :order)
        product :shop, "a shop"
        actor :buyer, "somebody who buys"
        define :order, "what was bought" do
          states #{said}
        end
        action :pay, "to pay", changes: :order, from: :open, to: :paid, by: :buyer
      SPEC
    end
    said = 'because: "the owner asked", about: :buyer'
    assert_equal life.(":open, :paid"), life.(":open, :paid, #{said}")
    assert_equal life.('open: "new", paid: "done"'), life.("#{said}, open: \"new\", paid: \"done\"")
  end

  def test_a_name_the_spec_does_not_know
    assert_raises(Vademecum::Unknown) { CAMPFIRE.draw(:scenario, :no_such) }
    assert_raises(Vademecum::Unknown) { CAMPFIRE.draw(:map, :message) }   # a map is of the product, an area or a place
  end

  private
    # A drawing that holds of the spec nothing but text: every line one that draw writes, no direction but its own, and
    # nothing Mermaid reads as more than text.
    def assert_inert(drawing)
      text = own(drawing)
      text.lines(chomp: true).drop(1).each do |line|
        assert_match STATEMENT, line, "no line of a name or a sentence's own"
      end
      # The one direction there may be is the first line of a box: an area of a map or a scenario of a journey.
      text.lines(chomp: true).each_cons(2) do |above, line|
        next assert_equal("    direction TB", line) if above.match?(/\A  subgraph (?:a|g\d*)_/)

        refute_match DIRECTION, line, "no direction of a name or a sentence"
      end
      refute_match(/[<>]/, text.gsub(%r{<br/>|->>|-->|\.->}, ""), "no markup")
      refute_match(/%%|\$\$|\[\[|`|fa[bklrs]?:fa-[\w-]|\r/, text, "no directive, math, choice, Markdown string or icon")
      refute_match(/[#;]/, text.gsub(/#(?:35|59|quot|lt|gt|\d+);/, ""), "no label ended early")
      decoded = text.gsub(/#(\d+);/) { $1.to_i.chr(Encoding::UTF_8) }
      refute_match(/\$\$|fa[bklrs]?:fa-[\w-]/, decoded, "no math and no icon once Mermaid has decoded its codes")
      refute_match(/\\n|\ufb02\u00b0/, decoded, "no row of a label but draw's own, once decoded too")
      refute_match(/\u00b6\u00df/, text, "nothing Mermaid takes for the end of one of its codes")
      refute_match(/(?:style|classDef).*:\S*#.*;/, text, "no line that Mermaid takes for a style")
      if text.start_with?("sequenceDiagram")   # what is a setting at the start of a text there
        refute_match(/^  (?:\w+ \w+ as |\w+->>\w+: |Note [^:]+: )\s*:?(?:no)?wrap:/, text, "no setting of a wrap")
      else
        refute_match(/&[#[:alpha:]]/, decoded, "no reference to an entity, once decoded too")
      end
      labels = text.scan(/^  (?:state "([^"]*)" as |\w+ --> \w+: (.*)$)/).flatten.compact
      refute_match(/^  \w+ --> \w+: .*:(?::|\s*$)/, text, "no colon that ends the text of a move")
      labels.each { refute_match(/[*\\]|(?<!\w)_|_(?!\w)/, it, "no Markdown in the picture of a life") }
    end

    # What a drawn scenario says follows each step, [the texts of the calls, the rows of the note], as a reader sees
    # them: Mermaid's codes decoded, the breaks of a label undone. The arrow to the service an action itself goes
    # through says its name alone and is no effect.
    def drawn_effects(book, name)
      system = book.lines(:product).first.name
      drawn  = own(book.draw(:scenario, name)).lines(chomp: true).drop(1).grep_v(/\A  (?:actor|participant) /)
      drawn.slice_before(/\A  (?:p_\w+->>p_#{system}: |Note over )/).map do |_, *rows|
        calls = rows.filter_map { it[/\A  p_#{system}->>p_\w+: (.*)/, 1] unless it.match?(/->>p_(\w+): \1\z/) }
        note  = rows.filter_map { it[/\A  Note right of p_#{system}: (.*)/, 1] }
                    .flat_map { it.split(/(?:<br\/>)?(?=• |… and )/) }
        [calls, note.grep(/\A• /).map { it.delete_prefix("• ") }].map { |texts| texts.map { shown(it) } }
      end
    end

    # A drawing without the settings of draw's own, which stand only at its top: what is left holds no other.
    def own(drawing) = drawing.delete_prefix("#{SETTINGS}\n").delete_prefix("#{TITLED}\n")

    # A label as Mermaid shows it, on one line.
    def shown(label)
      label.gsub("<br/>", " ").gsub("#8288;", "").gsub("#quot;", '"').gsub("#lt;", "<").gsub("#gt;", ">")
           .gsub(/#(\d+);/) { $1.to_i.chr(Encoding::UTF_8) }
    end

    # A drawing with plain spaces, for the no-break ones of the names on a map.
    def spaced(drawn) = drawn.tr("\u00a0", " ")

    # The names of what a map draws, sorted.
    def nodes(map) = map.scan(/^ +n_(\w+)[\[(]/).flatten.sort

    # The boxes of a map, { area => names of the things in it }, in the order drawn.
    def boxes(map)
      map.scan(/^  subgraph a_(\w+)\[.*?\n(.*?)^  end$/m)
         .to_h { |area, body| [area, body.scan(/^    n_(\w+)/).flatten] }
    end

    def tiny(source, area = nil, more = {})
      Dir.mktmpdir("vademecum-draw") do |dir|
        File.write(File.join(dir, "main.rb"), source)
        File.write(File.join(dir, "zone.rb"), area) if area
        more.each { |name, text| File.write(File.join(dir, name), text) }
        Vademecum.load(dir)
      end
    end

    # Every drawing of a spec as Mermaid: the map, the map of each area and place, each scenario and journey, and the
    # life of everything that has one.
    def every_drawing(book)
      [book.draw(:map), *book.names(:area, :place).map { book.draw(:map, it) },
       *book.names(:scenario, :journey).map { book.draw(:scenario, it) },
       *living(book).map { book.draw(:states, it.name) }]
    end

    def living(book) = book.lines(:actor, :place, :define)
                           .select { |line| book.locals.any? { it.owner == line.name && it.sort == :state } }
end
