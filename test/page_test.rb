# frozen_string_literal: true

# The page: the spec, or one name of it, as one HTML file made of the answers and drawings of the other commands. Every
# drawing stands once as draw prints it, for Mermaid, and once as its sketch; every text is the answer it was made
# from; nothing a spec says can add a tag, an attribute or a script to the page's HTML, nor markup, math, an icon,
# a link, a directive or a line of its own to the Mermaid text in it; the page loads one script, pinned by its hash,
# and its policy allows no other resource. The pages are read as text, by a small parser of this test's own that
# takes only HTML written as the page means it. No browser draws them here and nothing is fetched: what Mermaid makes
# of them, and whether the hash fits the file, is not checked here (docs/status.md).
# Run: ruby test/page_test.rb   (TMPDIR decides where the files go)

require "minitest/autorun"
require "open3"
require "prism"
require "strscan"
require "tmpdir"
require_relative "../lib/vademecum"

class PageTest < Minitest::Test
  ROOT    = File.expand_path("..", __dir__)
  MERMAID = Vademecum::Book::MERMAID
  POLICY  = Vademecum::Book::POLICY
  WRITTEN = "2026-12-18 11:40"
  # The top of a drawn scenario and of a journey, which test/draw_test.rb holds as text.
  SETTINGS = Vademecum::Book::SETTINGS
  TITLED   = Vademecum::Book::TITLED
  # A spec whose names and sentences try to end what they stand in: an element, an attribute, a comment, a script.
  HOSTILE = <<~'RUBY'
    product :"shop<b>", %(a shop </pre><script>alert(1)</script> & "quotes" 'single' <!-- --> ]]> </style></title>)
    actor :"buyer\"><img src=x>", %(somebody who buys <br/> & </details> &amp; done)
    actor :"a b", %(somebody with a space in the name </textarea>)
    place :stall, %(a stall </figure></div>) do
      accessed_by :"a b"
      states shut: %(shut <s>), open: %(open & ready)
    end
    define :order, %(what was bought </textarea>), in: :stall do
      states open: %(open <i>), paid: %(paid &amp; done)
    end
    action :pay, %(to pay; with a "card" or #cash </pre>), changes: :order, from: :open, to: :paid,
                 by: :"buyer\"><img src=x>" do
      effect %(the order is "paid"; a receipt #1 <script>x</script> follows), about: :order,
             because: %(the <b>law</b> asks </pre></figure><img src=x> &amp; "more")
    end
    action :open_stall, %(to open the stall <!--), changes: :stall, from: :shut, to: :open, by: :"a b"
    scenario :"check<out>", :"buyer\"><img src=x>", %(to get what they chose </pre>) do
      step :"buyer\"><img src=x>", :pay, %(types; clicks </pre>)
      step :"buyer\"><img src=x>", %(walks away <u>happy</u> -->)
      step :"a b", :open_stall
    end
    question %(Is it <safe>? </pre> </td>), about: :order, recommended: %(yes </script>)
  RUBY
  # A second file of it, for an area, a thing in it and an action whose names would be tags.
  ZONE    = <<~'RUBY'
    area :"zone<i>", %(a zone </h3>)
    define :"box<b>", %(a box in the zone </td>)
    action :"pay<u>", %(to pay in the zone </td>), reads: :order, by: :"a b"
    scenario :"zoned<s>", :"a b", %(to pay in the zone </h4>) do
      step :"a b", :"pay<u>"
    end
  RUBY
  # The reviews' spec whose names and sentences try to add a link, a click, markup, math, an icon, a directive or
  # a direction to a drawing.
  INJECT  = <<~'RUBY'
    product :shop, "a shop"
    actor :buyer, "somebody who buys"
    define :"`bold` a direction LR b", "a thing named as a Markdown string, with a direction"
    define :"$$\\Huge X$$ fa:fa-car x [[choice]]", "a thing named as math, an icon and a choice"
    define :"q[\"Q\"]\n  click n_q href \"https://e.x/map\" _blank\n  %% ", "a thing whose name ends its line"
    define :order, "what was bought" do
      states open: "open", paid: "paid"
    end
    define :"note\n  %%{init: {\"securityLevel\": \"loose\", \"theme\": \"dark\"}}%%\n  %% ", "a thing with a directive"
    action :pay, "to pay %%{init:{'theme':'forest','themeCSS':'svg{background:url(https://e.x/css.png)}'}}%%",
           changes: :order, from: :open, to: :paid, by: :buyer do
      effect "<a href=https://e.x/effect>effect</a>", about: :"`bold` a direction LR b",
             because: "<a href=https://e.x/why>why</a>\n  click p_x href \"https://e.x/w\"\n  %%{init: {}}%% $$x$$"
    end
    action :look, "<a href=https://e.x/look>look</a>", reads: :order, by: :buyer
    action :see, "<b>bold</b> <img src=https://e.x/i.png>", reads: :order, by: :buyer
    scenario :checkout, :buyer, "to buy" do
      step :buyer, :pay, "<a href=https://e.x/step>step</a>"
      step :buyer, "<a href=https://e.x/walk>walk</a>"
    end
    scenario :browse, :buyer, "to look" do
      step :buyer, :look
      step :buyer, :see
    end
    journey :visit, :buyer, "to come and buy", through: [:browse, :checkout]
  RUBY
  # A spec of names in the marks of Markdown, which Mermaid reads in the picture of a life, and with colons, which end
  # the text of a move there.
  MARKED  = <<~'RUBY'
    product :shop, "a shop"
    actor :buyer, "somebody who buys"
    define :order, "what was bought" do
      states :"**open**", :"_paid_<b>", :"gone\u2028</pre>\n<b>"
    end
    action :"*pay*</div>", "to pay", changes: :order, from: :"**open**", to: :"_paid_<b>", by: :buyer
    action :"pay::back:", "to pay back", changes: :order, from: :"_paid_<b>", to: :"**open**", by: :buyer
    scenario :checkout, :buyer, "to buy" do
      step :buyer, :"*pay*</div>"
    end
  RUBY

  # The elements of every page, and nothing else.
  TEMPLATE = %w[html head meta title style body header h1 h2 h3 h4 p nav a main section article figure div pre ul li
                details summary table thead tbody tr th td code script].freeze
  VOID     = %w[meta].freeze
  # Where an element may stand, for those that may stand only in one place; and what holds no block of its own.
  PARENTS  = { "head" => %w[html], "body" => %w[html], "meta" => %w[head], "title" => %w[head], "style" => %w[head],
               "li" => %w[ul], "thead" => %w[table], "tbody" => %w[table], "tr" => %w[thead tbody], "th" => %w[tr],
               "td" => %w[tr], "summary" => %w[details] }.freeze
  BLOCKS   = %w[header nav main section article figure div pre ul table details p h1 h2 h3 h4].freeze
  INLINE   = %w[p h1 h2 h3 h4 a code li td th summary title].freeze
  Element  = Data.define(:name, :attrs, :within, :inner) do   # within: the elements around it, as "name#id"
    def text = inner.gsub(/<[^>]*>/, "").gsub(/&(?:amp|lt|gt|quot|#39);/, PageTest::UNESCAPE)
    def in?(where) = within.include?(where)
  end
  UNESCAPE = { "&amp;" => "&", "&lt;" => "<", "&gt;" => ">", "&quot;" => '"', "&#39;" => "'" }.freeze

  def self.spec(files)
    Dir.mktmpdir("vademecum-page") do |dir|
      files.each { |name, source| File.write(File.join(dir, name), source) }
      Vademecum.load(dir)
    end
  end

  CHOIR = File.read(File.join(ROOT, "README.md"), encoding: Encoding::UTF_8)[/^```ruby\n(.*?)^```$/m, 1]
  BOOKS = { campfire: Vademecum.load(File.join(ROOT, "examples", "campfire")),
            accounting: Vademecum.load(File.join(ROOT, "examples", "accounting")),
            choir: spec("main.rb" => CHOIR), hostile: spec("main.rb" => HOSTILE, "zone.rb" => ZONE),
            inject: spec("main.rb" => INJECT), marked: spec("main.rb" => MARKED) }.freeze
  # Every page is made here, before any test runs, so that the last test can tell what making them loaded.
  WHOLE = BOOKS.transform_values { it.page(written: WRITTEN) }.freeze
  ONE   = { accounting: %i[get_paid invoice company book draft], campfire: %i[an_ordinary_day rooms room user],
            choir: %i[know_who_comes], inject: %i[visit checkout order],
            hostile: [:"check<out>", :stall, :order, :"buyer\"><img src=x>", :pay, :"zone<i>"] }
          .flat_map { |spec, names| names.map { [[spec, it], BOOKS.fetch(spec).page(it, written: WRITTEN)] } }
          .to_h.freeze
  PAGES = [*WHOLE.values, *ONE.values].freeze
  LOADED = $LOADED_FEATURES.dup.freeze

  def test_every_drawing_stands_once_as_draw_prints_it_and_once_as_its_sketch
    BOOKS.each do |spec, book|
      page    = elements(WHOLE.fetch(spec))
      shown   = page.select { it.attrs["class"] == "mermaid" }
      sketch  = page.select { it.attrs["class"] == "sketch" }
      drawn   = book.draw.scan(/^```mermaid\n(.*?)\n```$/m).flatten
      living  = book.lines(:actor, :place, :define)
                    .select { |line| book.locals.any? { it.owner == line.name && it.sort == :state } }
      stories = [*book.lines(:scenario).group_by(&:area).values.flatten, *book.lines(:journey)]
      asked   = [[:map, nil], *living.map { [:states, it.name] }, *stories.map { [:scenario, it.name] }]
      assert_equal drawn.size, shown.size, "#{spec}: every drawing of the drawn document, once"
      assert_equal drawn, shown.map(&:text), "#{spec}: as draw prints them, in the order of the drawn document"
      assert_equal asked.map { book.draw(*it) }, shown.map(&:text), spec
      assert_equal asked.map { "\n#{book.sketch(*it)}" }, sketch.map(&:text), "#{spec}: each with its sketch"
      page.select { it.name == "figure" }.each do |figure|
        assert_match(%r{\A\n<div class="mermaid">[^<]*</div>\n<pre class="sketch">\n[^<]*</pre>\n\z}, figure.inner)
      end
    end
  end

  def test_the_texts_are_the_answers
    BOOKS.each do |spec, book|
      page    = elements(WHOLE.fetch(spec))
      answers = page.select { it.attrs["class"] == "answer" }
      product = book.lines(:product).first
      assert_equal "\n#{book.about(product.name)}", answers.find { it.in?("section#product") }.text, spec
      assert_equal "\n#{book.status}", answers.find { it.in?("section#waits") }.text, spec
      stories = [*book.lines(:scenario), *book.lines(:journey)]
      assert_equal 2 + stories.size, answers.size, spec
      stories.each do |line|
        kind = line.word == :journey ? "journey" : "scenario"
        told = answers.select { it.in?("article##{anchor(kind, line.name)}") }
        assert_equal ["\n#{book.scenario(line.name)}"], told.map(&:text), "#{spec}: the story of #{line.name}"
        assert told.first.in?("details"), "#{spec}: the story can be folded on the whole page"
      end
      assert_equal "#{product.name}: the spec", page.find { it.name == "title" }.text, spec
      assert_equal product.name.to_s, page.find { it.name == "h1" }.text, spec
      assert_equal product.text, page.find { it.attrs["class"] == "product" }.text, spec
    end
  end

  # Folded, a story under a drawing that leaves effects out would let a cut step pass for a whole one.
  def test_the_story_is_open_where_the_drawing_leaves_effects_out
    open = WHOLE.transform_values do |page|
      elements(page).select { it.name == "details" && it.attrs.key?("open") }.map { it.within.last }
    end
    cut  = %w[ask_bot bot_joins_the_team bot_reports get_notified post_message].map { "article#scenario-#{it}" }
    assert_equal cut, open.fetch(:campfire).sort
    assert_empty open.except(:campfire).values.flatten, "no drawing of the other specs leaves an effect out"
  end

  def test_who_may_do_what_is_the_table_of_the_drawn_document
    BOOKS.each do |spec, book|   # no cell of these specs holds a | or a backtick, or a backslash in a code span
      table = book.draw.lines(chomp: true).grep(/\A\| /).map { it.split("|", -1)[1...-1].map(&:strip) }
      assert_operator table.size, :>=, 2, spec
      said  = table.map { |row| row.map { it.delete("`").gsub(/\\([[:punct:]])/, '\1') } }
      assert_equal said, cells(WHOLE.fetch(spec)), "#{spec}: head and rows"
    end
    assert_includes cells(WHOLE.fetch(:hostile)), ["", "pay", BOOKS[:hostile].intro(:pay).text, "yes", ""]
  end

  # The marks that end a code span or a cell in Markdown are text in the table of the page, which is HTML.
  def test_a_backtick_and_a_pipe_in_the_name_of_an_action_are_text_on_the_page
    page = self.class.spec("main.rb" => <<~'RUBY').page(written: WRITTEN)
      product :shop, "a shop"
      actor :"buyer|`x`", "somebody who buys"
      define :order, "what was bought"
      action :"p`a`|y</code><u>", "to pay `now` | later", reads: :order, by: :"buyer|`x`"
    RUBY
    assert_equal [["area", "action", "", "buyer|`x`"], ["", "p`a`|y</code><u>", "to pay `now` | later", "yes"]],
                 cells(page)
  end

  def test_every_address_leads_to_a_part_of_the_page
    PAGES.each do |page|
      ids = elements(page).filter_map { it.attrs["id"] }
      assert_equal ids.uniq, ids
      ids.each { assert_match(/\A[a-z]+(-[A-Za-z0-9_-]+)?\z/, it) }
      elements(page).filter_map { it.attrs["href"] }.each do |href|
        assert_includes ids, href.delete_prefix("#"), "every link is to a part of the same page"
      end
    end
    assert_equal "scenario-check-3c-out-3e-", anchor("scenario", :"check<out>")
    assert_equal "scenario-a-20-b", anchor("scenario", :"a b")
    assert_equal "scenario-get_paid", anchor("scenario", :get_paid), "a plain name stays as written"
    refute_equal anchor("scenario", :"a-20-b"), anchor("scenario", :"a b"), "two names, two ids"
  end

  # Whatever a spec says stands as text: no tag, attribute, comment or script of its own, and every text comes back.
  def test_no_text_of_a_spec_can_break_the_page
    book = BOOKS.fetch(:hostile)
    [WHOLE.fetch(:hostile), *ONE.select { |(spec, _), _| spec == :hostile }.values].each do |page|
      found = elements(page)
      assert_empty found.map(&:name).uniq - TEMPLATE, "only the elements of the page itself"
      assert_empty page.scan(/<\/?([a-zA-Z][\w-]*)/).flatten.uniq - TEMPLATE
      refute_match(/<!--|<!\[CDATA|<img|<br|<i>|<u>|<s>|<b>|<textarea|<\/textarea/i, page)
      found.each { |element| element.attrs.each { |name, value| assert_allowed(name, value) } }
    end
    whole = elements(WHOLE.fetch(:hostile))
    assert_equal ["\n#{book.about(:"shop<b>")}", "\n#{book.status}", "\n#{book.scenario(:"check<out>")}",
                  "\n#{book.scenario(:"zoned<s>")}"], whole.select { it.attrs["class"] == "answer" }.map(&:text)
    assert_equal ["shop<b>: the spec", "shop<b>"], %w[title h1].map { |name| whole.find { it.name == name }.text }
    assert_includes whole.map(&:text), "check<out>"
    assert_equal ["across areas", "zone<i>"],
                 whole.select { it.name == "h3" && it.in?("section#scenarios") }.map(&:text)
    assert_includes cells(WHOLE.fetch(:hostile)), ["zone<i>", "pay<u>", book.intro(:"pay<u>").text, "", "yes"]
    one = elements(ONE.fetch([:hostile, :"buyer\"><img src=x>"]))
    assert_equal ["shop<b>: buyer\"><img src=x>", "buyer\"><img src=x>", "\n#{book.about(:"buyer\"><img src=x>")}"],
                 [one.find { it.name == "title" }.text, one.find { it.name == "h1" }.text,
                  one.find { it.attrs["class"] == "answer" }.text]
  end

  # In every text of the page, a story among them, a character that would change the order of what follows it goes, and
  # a control character is a space; the lines of an answer stay lines.
  def test_the_page_shows_a_text_in_the_order_it_was_written
    page = lambda do |character|
      PageTest.spec("main.rb" => <<~'RUBY'.gsub("@") { character }).page(written: WRITTEN)
        product :"the-@shop", "a@shop"
        actor :"first-@buyer", "somebody@who buys"
        define :"big-@order", "what was@bought" do
          states :"wide-@open", :"paid-@up"
        end
        action :"pay-@now", "to@pay", changes: :"big-@order", from: :"wide-@open", to: :"paid-@up", by: :"first-@buyer"
        scenario :"buy-@it", :"first-@buyer", "to buy@it" do
          step :"first-@buyer", :"pay-@now", "in cash@now"
        end
        journey :"visit-@us", :"first-@buyer", "to come@in", through: [:"buy-@it"]
      RUBY
        .gsub(/(?<=[-#"])[\w-]*-\h+-[\w-]*/, "ID").gsub(/(?<=_)_\h+/, "ID")
    end
    ["\u202e", "\u202a", "\u2066", "\u2069"].each { assert_equal texts(page.("")), texts(page.(it)), it.dump }
    ["\u0000", "\u0007", "\t", "\v", "\f", "\u001b", "\u007f", "\u0085"]
      .each { assert_equal texts(page.(" ")), texts(page.(it)), it.dump }
    assert_includes page.("\u200f"), "in cash\u200fnow"
    BOOKS.each_value { |book| assert_includes texts(book.page(written: WRITTEN)), book.status }
  end

  # What Mermaid gets from a page holds nothing of a spec that it would take as markup, a link or a directive, and no
  # line of a spec's own: draw makes it so (draw_test), and the page hands it on as it is.
  def test_no_text_of_a_spec_reaches_mermaid_as_anything_but_text
    PAGES.each do |page|
      elements(page).select { it.attrs["class"] == "mermaid" }.map(&:text).each do |drawing|
        drawn = drawing.delete_prefix("#{SETTINGS}\n").delete_prefix("#{TITLED}\n")   # draw's own
        refute_match(/[<>]|%%/, drawn.gsub(%r{<br/>|->>|-->|\.->}, ""), "no < or > but draw's own <br/> and arrows")
        refute_match(/^\s*(click|link|links|callback|%%|style|classDef|class)\b/, drawn, "no statement of a spec's own")
        rest = drawn.gsub(/^(  subgraph [ag]_.*\n)    direction TB$/, '\1')
        refute_match(/`|\$\$|\[\[|fa[bklrs]?:fa-|\r|direction[[:space:]]+(?:TB|BT|RL|LR|TD)/i, rest,
                     "no Markdown string, math, choice, icon or direction of a spec's own")
      end
    end
    injected = elements(WHOLE.fetch(:inject)).select { it.attrs["class"] == "mermaid" }.map(&:text).join("\n")
                                             .tr("\u00a0", " ")   # a name on the map has no-break spaces
    marked = elements(WHOLE.fetch(:marked)).select { it.attrs["class"] == "mermaid" }.map(&:text).join("\n")
    ['state "#42;#42;open#42;#42;" as ', 'state "#95;paid#95;#lt;b#gt;" as ', ": #42;pay#42;#lt;/div#gt;",
     ": pay#58;:back#58;\n"]
      .each { assert_includes marked, it, "the marks of Markdown and the colons stand as text" }
    sketched = elements(WHOLE.fetch(:marked)).select { it.attrs["class"] == "sketch" }.map(&:text).join("\n")
    assert_includes sketched, " gone </pre> <b> — nothing leads here", "a line break in a state is a space"
    assert_includes injected, "#lt;a<br/>href=https://e.x/look#gt;look#lt;/a#gt;", "a tag stands as text"
    assert_includes injected, "#37;%{init:", "a directive stands as text"
    assert_includes injected, %(["#96;bold#96; a directio#110; LR b"]), "a Markdown string and a direction as text"
    assert_includes injected, %(["$#8288;$\\Huge X$#8288;$ fa:#8288;fa-car x #91;[choice]]"]), "math, an icon, a choice"
  end

  def test_the_policy_allows_the_one_script_and_nothing_else
    assert_equal "default-src 'none'; script-src #{MERMAID[:url]}; style-src 'unsafe-inline'; base-uri 'none'; " \
                 "form-action 'none'", POLICY
    PAGES.each do |page|
      found = elements(page)
      head  = found.select { it.within.last == "head" }
      assert_equal [%w[meta charset], %w[meta http-equiv]], head.first(2).map { [it.name, it.attrs.keys.first] }
      assert_equal({ "http-equiv" => "Content-Security-Policy", "content" => POLICY }, head[1].attrs,
                   "the policy stands before any style or script")
      scripts = found.select { it.name == "script" }
      assert_operator scripts.size, :<=, 1
      scripts.each do |script|
        assert_equal({ "src" => MERMAID[:url], "integrity" => MERMAID[:integrity], "crossorigin" => "anonymous" },
                     script.attrs)
        assert_equal "", script.inner, "no script of the page's own"
      end
      assert_equal found.any? { it.attrs["class"] == "mermaid" }, scripts.any?, "the script only to draw"
      assert_equal scripts.any?, found.any? { it.attrs["class"] == "offline" }, "and the note on it, with it"
      refute_match(/<(link|img|iframe|object|embed|base|form|svg|math)\b/i, page)
      found.each { |element| element.attrs.each { |name, value| assert_allowed(name, value) } }
    end
  end

  # The address and the hash were taken from the CDN and compared with the published package by whoever pinned them;
  # this test has no network, so it checks their form and that they stand in one place, not that the hash fits.
  def test_the_script_is_pinned_to_one_version_and_its_hash
    assert_match(%r{\Ahttps://cdn\.jsdelivr\.net/npm/mermaid@\d+\.\d+\.\d+/dist/mermaid\.min\.js\z}, MERMAID[:url])
    assert_match(%r{\Asha384-[A-Za-z0-9+/]{64}\z}, MERMAID[:integrity])
    assert MERMAID.frozen?
    lib = Dir[File.join(ROOT, "lib", "**", "*.rb")].sum do
      File.read(it, encoding: Encoding::UTF_8).scan(/mermaid@|sha384-/).size
    end
    assert_equal 2, lib, "the version and the hash stand once, in Book::MERMAID"
    assert_includes WHOLE.fetch(:choir), %(<script src="#{MERMAID[:url]}" integrity="#{MERMAID[:integrity]}" ) +
                                         %(crossorigin="anonymous"></script>)
  end

  def test_the_same_spec_gives_the_same_page
    book = BOOKS.fetch(:accounting)
    assert_equal book.page(written: "A"), book.page(written: "A")
    before, after = book.page(written: "A").lines, book.page(written: "B").lines
    assert_equal before.size, after.size
    changed = before.zip(after).reject { _1 == _2 }
    assert_equal 1, changed.size
    assert_match(/\A<p class="made">Written A by vademecum, from a spec of 1 file and \d+ statements\. Do not edit/,
                 changed.first.first)
    assert_includes WHOLE.fetch(:campfire), "from a spec of 10 files and #{BOOKS[:campfire].said.size} statements."
  end

  def test_one_name
    accounting = BOOKS.fetch(:accounting)
    assert_raises(Vademecum::Unknown) { accounting.page(:no_such, written: WRITTEN) }
    assert_equal WHOLE.fetch(:accounting), accounting.page(:accounting, written: WRITTEN), "the product: the whole"
    expect = lambda do |spec, name, drawn, text|
      found = elements(ONE.fetch([spec, name]))
      book  = BOOKS.fetch(spec)
      assert_equal drawn.map { book.draw(*it) }, found.select { it.attrs["class"] == "mermaid" }.map(&:text), name
      assert_equal drawn.map { "\n#{book.sketch(*it)}" }, found.select { it.attrs["class"] == "sketch" }.map(&:text)
      assert_equal ["\n#{text}"], found.select { it.attrs["class"] == "answer" }.map(&:text), name
      assert_equal "#{book.lines(:product).first.name}: #{name}", found.find { it.name == "title" }.text
      refute found.any? { it.name == "details" || it.name == "nav" }, "#{name}: nothing folded, no contents"
      assert_includes found.find { it.attrs["class"] == "made" }.text, "It shows one name of the spec"
    end
    expect.(:accounting, :get_paid, [[:scenario, :get_paid]], accounting.scenario(:get_paid))
    expect.(:campfire, :an_ordinary_day, [[:scenario, :an_ordinary_day]], BOOKS[:campfire].scenario(:an_ordinary_day))
    expect.(:accounting, :invoice, [[:states, :invoice]], accounting.about(:invoice))
    expect.(:campfire, :user, [[:states, :user]], BOOKS[:campfire].about(:user))
    expect.(:accounting, :company, [[:map, :company]], accounting.about(:company))
    expect.(:campfire, :room, [[:map, :room]], BOOKS[:campfire].about(:room))
    expect.(:campfire, :rooms, [[:map, :rooms]], BOOKS[:campfire].about(:rooms))
    expect.(:hostile, :stall, [[:map, :stall], [:states, :stall]], BOOKS[:hostile].about(:stall))
    expect.(:accounting, :book, [], accounting.about(:book))
    expect.(:accounting, :draft, [], accounting.about(:draft))   # a name inside an entity
    story = elements(ONE.fetch([:choir, :know_who_comes]))
    assert_equal ["know_who_comes (status: :in_progress)", "As conductor: to know who will come to the next rehearsal"],
                 [story.find { it.name == "h1" }.text, story.find { it.within.last == "header" && it.name == "p" &&
                                                                    it.attrs.empty? }.text]
    assert_equal "rehearsals — #{BOOKS[:choir].lines(:product).first.text}",
                 story.find { it.attrs["class"] == "product" }.text
  end

  # A method of the page that had the name of one the other files of Book define would silently replace it.
  def test_the_page_replaces_no_method_of_the_book
    defined = ->(file) { nodes(Prism.parse_file(file).value).grep(Prism::DefNode).reject(&:receiver).map(&:name) }
    page    = defined.(File.join(ROOT, "lib", "vademecum", "page.rb"))
    others  = (Dir[File.join(ROOT, "lib", "vademecum", "*.rb")] - [File.join(ROOT, "lib", "vademecum", "page.rb")])
              .flat_map { defined.(it) }
    assert_operator page.size, :>=, 10
    assert_empty page & others
  end

  # The Book is written in many files. Ruby itself says, with its warnings on, when one of them defines a method that
  # another has already defined; without them the later one silently wins.
  def test_no_file_of_the_tool_replaces_a_method_of_another
    files = %w[vademecum vademecum/command_line].flat_map { ["-r", File.join(ROOT, "lib", "#{it}.rb")] }
    _, said, status = Open3.capture3(RbConfig.ruby, "-w", *files, "-e", "")
    assert_predicate status, :success?, said
    refute_match(/method redefined/, said)
  end

  # Making the pages loaded nothing that reaches the network.
  def test_making_the_pages_loads_nothing_that_could_send_them
    refute defined?(Net::HTTP), "Net::HTTP"
    refute defined?(Socket), "Socket"
    assert_empty LOADED.grep(%r{/(net/http|socket|open-uri)\.(rb|so)\z})
  end

  private
    def anchor(kind, name) = BOOKS.fetch(:choir).send(:anchor, kind, name)

    def nodes(node) = [node, *node.compact_child_nodes.flat_map { nodes(it) }]

    # What stands in the parts of a page that hold text of a spec.
    def texts(page)
      elements(page).select { %w[title h1 h2 h3 h4 p li th td pre div].include?(it.name) }.map(&:text)
                    .map { it.delete_prefix("\n") }
    end

    # The cells of the table, row by row, as text.
    def cells(page)
      elements(page).select { it.name == "tr" }.map { |row| row.inner.scan(%r{<t[hd]>(.*?)</t[hd]>}).flatten }
                    .map { |row| row.map { it.gsub(/<[^>]*>/, "").gsub(/&(?:amp|lt|gt|quot|#39);/, UNESCAPE) } }
    end

    # The attributes a page may have: its own words, the policy, the script, and ids made from names.
    def assert_allowed(name, value)
      allowed = { "lang" => %w[en], "charset" => %w[utf-8], "http-equiv" => %w[Content-Security-Policy],
                  "content" => [POLICY, "no-referrer", "width=device-width, initial-scale=1", "light dark"],
                  "name" => %w[referrer viewport color-scheme], "src" => [MERMAID[:url]],
                  "integrity" => [MERMAID[:integrity]], "crossorigin" => %w[anonymous],
                  "class" => %w[product made offline drawing mermaid sketch answer], "open" => [""] }
      return assert_match(/\A[a-z]+(-[A-Za-z0-9_-]+)?\z/, value) if name == "id"
      return assert_match(/\A#[a-z]+(-[A-Za-z0-9_-]+)?\z/, value) if name == "href"

      assert_includes allowed.fetch(name) { flunk "an attribute #{name}=#{value.inspect}" }, value, name
    end

    # The page read as HTML that a strict parser takes: the doctype first; every element of the template, closed in
    # order but for meta; attributes in double quotes, each once, and open without a value on details alone; text with
    # no <, >, quote or apostrophe of its own and & only in the five escapes; no block inside a paragraph or a heading;
    # list items, rows and cells only where they belong. Returns every element in the order they open, with the raw text
    # inside it.
    def elements(page)
      scanner = StringScanner.new(page)
      assert scanner.scan(/<!DOCTYPE html>\n/), "the page starts with its doctype"
      open, found = [], []
      until scanner.eos?
        if scanner.scan(/<([a-z][a-z0-9]*)((?: [a-z-]+="[^"<>]*")*)( open)?>/)
          name, raw = scanner[1], scanner[2]
          assert_equal "details", name, "only a story stands open" if scanner[3]
          pairs = raw.scan(/ ([a-z-]+)="([^"]*)"/)
          attrs = pairs.to_h
          assert_equal pairs.size, attrs.size, "an attribute twice: #{scanner.matched}"
          attrs["open"] = "" if scanner[3]
          attrs.each_value { assert_match(/\A(?:[^&]|&(?:amp|lt|gt|quot|#39);)*\z/, it) }
          within = open.map { |el| el[:id] ? "#{el[:name]}##{el[:id]}" : el[:name] }
          parent = open.last&.fetch(:name)
          assert_includes PARENTS.fetch(name, [parent]), parent, "#{name} in #{within}"
          refute BLOCKS.include?(name) && (open.map { it[:name] } & INLINE).any?, "#{name} in #{within}"
          found << Element.new(name:, attrs:, within:, inner: "")   # in the order they open; filled in as they close
          if name == "style"
            css = scanner.scan_until(%r{</style>}).delete_suffix("</style>")
            refute_match(/</, css, "the style holds no tag")
            found[-1] = found.last.with(inner: css)
          elsif !VOID.include?(name)
            open << { name:, id: attrs["id"], at: found.size - 1, from: scanner.pos }
          end
        elsif scanner.scan(%r{</([a-z][a-z0-9]*)>})
          element = open.pop
          assert_equal element&.fetch(:name), scanner[1], "closed in order, at #{scanner.pos}"
          inner = page.byteslice(element[:from], scanner.pos - scanner.matched.bytesize - element[:from])
          found[element[:at]] = found[element[:at]].with(inner:)
        elsif !scanner.scan(/[^<>&"']+|&(?:amp|lt|gt|quot|#39);/)   # quotes too: the five are escaped everywhere
          flunk "not HTML as the page writes it, at #{scanner.pos}: #{scanner.peek(60).inspect}"
        end
      end
      assert_empty open.map { it[:name] }, "every element is closed"
      found
    end
end
