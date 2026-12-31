# frozen_string_literal: true

# covered without names: the names that the test files of a project carry, read as text and set against the spec.
# The answer is tested from values, without files; the walk on scratch trees, without a spec; the two markers on small
# invented test files of many technologies, with what they are known to take wrongly and to miss; and projects end to
# end through the command line, with covered NAME…, which reads no file and answers as it did before.
# Run: ruby test/covered_test.rb   (TMPDIR decides where the files go)

require "minitest/autorun"
require "fileutils"
require "json"
require "open3"
require "stringio"
require "timeout"
require "tmpdir"
require_relative "../lib/vademecum"
require_relative "../lib/vademecum/command_line"

class CoveredTest < Minitest::Test
  ROOT       = File.expand_path("..", __dir__)
  ACCOUNTING = File.join(ROOT, "examples", "accounting", "accounting.rb")
  Tests      = Vademecum::Tests
  # An invented shop: a scenario the system does and one whose name cannot stand in a marker, two in progress, a draft,
  # a question near an action, an action of no scenario, a condition left to a reading, a name no case can carry.
  SHOP = <<~RUBY
    product :shop, "a small shop"
    actor :owner, "who runs the shop"
    actor :clerk, "who serves at the counter"
    define :order, "an order" do
      states :open, :paid
    end
    define :refund, "money given back"
    action :take, "to take an order", creates: :order, by: [:owner, :clerk]
    action :look, "to look at an order", reads: :order, by: [:owner, :clerk]
    action :pay, "to mark an order paid", changes: :order, from: :open, to: :paid, by: :owner
    action :give_back, "to give money back", creates: :refund, by: :owner, if: "the order was paid"
    action :cancel, "to cancel an order", deletes: :order, by: :owner, if: :open
    action :count, "to count the orders", reads: :order, by: :clerk
    scenario :sell, :clerk, "to sell" do
      step :clerk, :take
      step :clerk, :look
    end
    scenario :"walk-in", :clerk, "to serve somebody who walks in" do
      step :clerk, :take
    end
    scenario :get_paid, :owner, "to get paid", status: :in_progress do
      step :owner, :pay
    end
    scenario :close_day, :owner, "to close the day", status: :in_progress do
      step :owner, :look
    end
    scenario :refund_order, :owner, "to give money back", status: :draft do
      step :owner, :give_back
      step :owner, :cancel
    end
    question "May a clerk see what an order cost?", about: :look
    define :tip, "a tip left at the counter"
    action :"tip-in", "to leave a tip", creates: :tip, by: :clerk
  RUBY
  # Small test files of many technologies: every form of the two markers that is read, what is not read, and the
  # false matches the patterns are known to take. A tab, CRLF and a byte that is not UTF-8 are put in below.
  SAMPLES = <<~'TEXT'.split(/^=== (\S+)\n/).drop(1).each_slice(2).to_h.transform_values { it.sub("<TAB>", "\t") }
      === ruby_minitest_test.rb
      # scenario :get_paid
      class GetPaidTest < ActionDispatch::IntegrationTest
        test "scenario :change_accountant, the owner lets one out and another in" do
        end
        # Scenario :open_the_books, a capital
        # covers scenario :get_paid.
        # is this scenario :get_paid?
        # scenario :get_paid_twice
        # scenario  :get_paid, two spaces
        # scenario<TAB>:get_paid, a tab
        scenario(:get_paid)
        my_scenario :get_paid
        @scenario = scenario ? scenario :default
        def test_book_owner_refused; end
        test "book.accountant.not_issued.refused" do; end
        test "book.owner.refused twice" do; end
        test "book.owner.refused_twice" do; end
        test "xbook.owner.refused" do; end
        %w[owner accountant].each { |who| test "issue.#{who}.refused" do; end }
        NAME = "book.accountant." \
               "outside.refused"
        # See book.owner.refused.
        # book.owner.refused, send.owner.allowed; (mark_paid.owner.allowed)
        assert book.owner.allowed
        assert invoice.book.owner.allowed
        load "cases/book.owner.refused.yml"
        # book::owner::refused book#owner#refused book/owner/refused book_owner_refused Book.Owner.Refused
        # draft_invoice.owner.allowed.
      end
      === rspec_spec.rb
      RSpec.describe "permissions" do
        it "issue.owner.allowed", scenario: :get_paid do
        end
        it "walks the steps", :scenario => :get_paid do
        end
        describe "book" do
          describe "accountant" do
            it "refused" do; end
          end
        end
        scenario "get_paid" do; end
        scenario :pending
      end
      === test_python.py
      # scenario :get_paid
      @pytest.mark.scenario("get_paid")
      @pytest.mark.parametrize("case", ["send.owner.allowed", "send.owner.outside.refused"])
      def test_send_accountant_refused():
          """send.accountant.refused"""
      def helper(scenario :str, other: int): ...
      name = f"send.{who}.refused"
      ok = resp.json().send.owner.allowed
      if send.owner.allowed: pass
      === web.test.ts
      // scenario :get_paid
      test("mark_paid.owner.allowed", () => {});
      test.each(["owner", "accountant"])("mark_paid.%s.refused", (who) => {});
      it(`issue.${who}.refused`, () => {});
      const scenario :Scenario = load();
      expect(res.body.issue.owner.allowed).toBe(true);
      if (issue.owner.allowed) {}
      import x from "./fixtures/issue.owner.refused.json";
      /* scenario :open_the_books */
      === paid_test.go
      // scenario :get_paid
      func TestGetPaid(t *testing.T) {
      	t.Run("book.accountant.issued.allowed", func(t *testing.T) {})
      	// TestPerm/book/owner/refused
      }
      === PaidTest.java
      /** scenario :get_paid */
      class PaidTest {
        @DisplayName("scenario :change_accountant")
        @Tag("scenario:get_paid")
        @Test void book_owner_refused() {}
        String s = cond ? scenario :fallback;
      }
      === paid.feature
      # scenario :get_paid
      @scenario:get_paid
      Feature: Getting paid
        Scenario: get_paid
        Scenario: :change_accountant the owner changes the accountant
          Examples:
            | book.owner.refused | 403 |
            |send.owner.allowed|200|
      === paid.rs
      // scenario :get_paid
      fn book_owner_refused() {} // book.owner.refused
      // book::owner::refused
      === paid_test.exs
      # scenario :get_paid
      @tag scenario: :get_paid
      test "book.owner.refused", %{conn: conn} do
      describe "scenario :change_accountant" do
      === cases.yml
      # scenario :get_paid
      scenario: get_paid
      cases:
        - book.owner.refused
        - name: book.accountant.issued.allowed
      folded: >
        mark_paid.owner.
        outside.refused
  TEXT
    .merge("cases.csv" => "name,status\nbook.owner.refused,403\n\"book.accountant.issued.allowed\",200\n" \
                          "scenario :get_paid,x\n".gsub("\n", "\r\n"),
           "cases.json" => %({"cases": ["book.owner.refused"], "path": "a\\/book.owner.allowed", ) +
                           %("file": "x/issue.owner.refused.json"}\n),
           "odd_test.rb" => "# wystaw_fakturę.Clerk.refused\n\xFF# scenario :get_paid\n".b).freeze
  # What the walk finds in them, file by file and line by line. Read: scenario :NAME in a comment of any language,
  # a title, a CSV cell, after two spaces or a tab, before a full stop or a question mark; a case's name in a title,
  # a comment, a list, a row of a table, before a full stop or a space, in other letters. Taken wrongly: badly spaced
  # code (scenario :fallback, :str, :Scenario, :default, :pending), code that reads like a name (if
  # send.owner.allowed:, if (issue.owner.allowed), assert book.owner.allowed), a path in JSON (a\/book.owner.allowed);
  # tokens such as xbook.owner.refused and res.body.issue.owner.allowed are found, and the answer says nothing of
  # them. Not read: RSpec metadata, ExUnit and JUnit tags, pytest marks, Gherkin titles and tags, Scenario with
  # a capital, scenario(:x), a name without its dots, with :: # / or capitals, put together by the program, broken
  # over two lines, longer (refused_twice) or followed by .json.
  MARKERS = {
    "PaidTest.java" => "1 :get_paid; 3 :change_accountant; 6 :fallback",
    "cases.csv" => "2 book.owner.refused; 3 book.accountant.issued.allowed; 4 :get_paid",
    "cases.json" => "1 book.owner.allowed; 1 book.owner.refused",
    "cases.yml" => "1 :get_paid; 4 book.owner.refused; 5 book.accountant.issued.allowed",
    "odd_test.rb" => "1 wystaw_fakturę.Clerk.refused; 2 :get_paid",
    "paid.feature" => "1 :get_paid; 7 book.owner.refused; 8 send.owner.allowed",
    "paid.rs" => "1 :get_paid; 2 book.owner.refused",
    "paid_test.exs" => "1 :get_paid; 3 book.owner.refused; 4 :change_accountant",
    "paid_test.go" => "1 :get_paid; 3 book.accountant.issued.allowed",
    "rspec_spec.rb" => "2 issue.owner.allowed; 12 :pending",
    "ruby_minitest_test.rb" => "1 :get_paid; 3 :change_accountant; 6 :get_paid; 7 :get_paid; 8 :get_paid_twice; " \
                               "9 :get_paid; 10 :get_paid; 13 :default; 15 book.accountant.not_issued.refused; " \
                               "16 book.owner.refused; 18 xbook.owner.refused; 22 book.owner.refused; " \
                               "23 book.owner.refused; 23 mark_paid.owner.allowed; 23 send.owner.allowed; " \
                               "24 book.owner.allowed; 25 invoice.book.owner.allowed; " \
                               "28 draft_invoice.owner.allowed",
    "test_python.py" => "1 :get_paid; 3 send.owner.allowed; 3 send.owner.outside.refused; " \
                        "5 send.accountant.refused; 6 :str; 9 send.owner.allowed",
    "web.test.ts" => "1 :get_paid; 2 mark_paid.owner.allowed; 5 :Scenario; 6 res.body.issue.owner.allowed; " \
                     "7 issue.owner.allowed; 9 :open_the_books"
  }.freeze

  # What every answer ends with, and what it says of the cases without a name.
  NAMELESS = "Cases without a name the tool can look for: 1 left to a reading and 2 cases under names that " \
             "cannot\n    be used. To list them:\n      vademecum cases"
  LAST = "The tool reads names: it does not run a test, and cannot tell whether a test under a name passes or\n    " \
         "tests what the name says."

  # What covered NAME… says of Campfire with five scenarios given, as before covered read the tests.
  NOT_COVERED = %i[sign_in_with_password back_in_by_mail back_in_with_admin back_in_by_operator close_account
                   undo_mistaken_ban turn_on_notifications get_notified create_open_room create_closed_room
                   start_direct_conversation talk_from_profile phone_next_to_laptop move_from_another_chat
                   bot_joins_the_team remove_someone_harmful find_message first_run invite_people]
                .map { ":#{it}" }.join(", ")

  def setup    = @dir = Dir.mktmpdir("vademecum-covered")
  def teardown = FileUtils.remove_entry(@dir)

  # The answer, from values

  def test_with_no_test_file_read_it_says_what_it_looked_for_and_the_numbers
    assert_equal <<~TEXT.chomp, shop.covered_by(found(read: 0, looked: 2))
      Test files read: 0. Looked at 2 files and directories under the current directory for files below
          test/, tests/, spec/, specs/, e2e/, __tests__/, cypress/ or playwright/, and for files named
          *_test.*, *.test.*, test_*.*, test.*, tests.*, *_spec.*, *.spec.*, *Test.*, *Tests.* or
          *.feature. To name scenarios yourself:
            vademecum covered NAME…
      Scenarios the system does (no status:): 2. The end-to-end test of each would carry scenario :NAME:
          :sell
      Scenarios in progress (status: :in_progress): 2: :get_paid, :close_day.
      Scenarios whose names cannot stand in scenario :NAME, so the tool cannot look for them (only
          letters, digits and _ can): :"walk-in" (main.rb:18)
      Permission cases: 12 cases of 7 actions; vademecum cases lists them, one test under each name.
        of scenarios the system does: 4 cases of 2 actions. An open question holds 2 cases of 1 action: no
            test is expected until the owner answers.
        of scenarios in progress: 2 cases of 1 action.
        of no scenario: 2 cases of 2 actions.
      #{NAMELESS}
      #{LAST}
    TEXT
  end

  # A spec that does not stand directly in the current directory, or that is the current directory itself: nothing is
  # read, the first row says why and what to do, then the numbers. Run at the root is said only of a spec outside it.
  def test_a_spec_that_does_not_stand_here_reads_nothing_and_says_where_to_run_it
    { ["../shop", :elsewhere] => <<~TEXT, [".", :itself] => <<~ITSELF, ["./sub/vademecum", :below] => <<~BELOW,
      No test file was read: the spec ../shop does not stand directly in the current directory, so the
          tool does not know which project's tests are its. Run this at the root of the project:
            vademecum covered
    TEXT
      No test file was read: the spec is the current directory itself, so the tool does not know where the
          project's tests are. Run this from the directory that holds the spec's directory:
            vademecum covered
    ITSELF
      No test file was read: the spec ./sub/vademecum does not stand directly in the current directory, so
          the tool does not know which project's tests are its. Run this from the directory that holds the
          spec's directory:
            vademecum covered
    BELOW
      ["./vademecum/main.rb", :within, "./vademecum"] => <<~WITHIN, ["spec/main.rb", :within, "./spec"] => <<~SPEC }
      No test file was read: the spec ./vademecum/main.rb does not stand directly in the current
          directory, so the tool does not know which project's tests are its. Give the spec's directory as
          DIR (./vademecum), or no DIR.
    WITHIN
      No test file was read: the spec spec/main.rb does not stand directly in the current directory, so
          the tool does not know which project's tests are its. Give the spec's directory as DIR (./spec).
    SPEC
      .each do |(given, why, instead), said|
        answer = shop.covered_by(Tests.away(given, why, instead))
        assert answer.start_with?(said), answer
        assert_equal shop.covered_by(found(read: 0)).lines.drop(5), answer.lines.drop(said.lines.size),
                     "then the numbers, as with no file read"
      end
  end

  def test_scenarios_against_their_marks
    places = %w[test/a_test.rb:1 test/a_test.rb:9 test/b_test.rb:2 test/c_test.rb:3 test/d_test.rb:4 test/a_test.rb:1]
    scenarios = [*places.map { [:sell, it] }, [:get_paid, "test/pay_test.rb:1"],
                 [:refund_order, "test/refund_test.rb:1"], [:sel, "test/a_test.rb:5"], [:take, "test/a_test.rb:6"],
                 [:walk, "test/walk_test.rb:1"]]
    answer = shop.covered_by(found(scenarios:)).lines(chomp: true)
    assert_equal <<~TEXT.lines(chomp: true), answer[1, 15]
      Scenarios the system does (no status:): 2; the test files read name 1.
        :sell — named at test/a_test.rb:1, test/a_test.rb:9, test/b_test.rb:2 and 2 more
      Scenarios in progress (status: :in_progress): 2; the test files read name 1.
        :get_paid — named at test/pay_test.rb:1. Is it finished? Then take status: off at main.rb:21.
            Questions along its way: 0.
        no test file that was read names it yet: :close_day
      Drafts (status: :draft): 1; the test files read name 1.
        :refund_order — a test file names a draft: the owner has not agreed to it; named at
            test/refund_test.rb:1
      On test files, and no scenario of the spec:
        scenario :sel at test/a_test.rb:5. Did you mean :sell?
        scenario :take at test/a_test.rb:6: :take is an action (main.rb:8), not a scenario.
        scenario :walk at test/walk_test.rb:1. Did you mean :walk-in?
      Scenarios whose names cannot stand in scenario :NAME, so the tool cannot look for them (only
          letters, digits and _ can): :"walk-in" (main.rb:18)
    TEXT
    named = shop.covered_by(found(scenarios: %i[sell get_paid close_day].map { [it, "t/b_test.rb:2"] }))
    assert_includes named, "  :close_day — named at t/b_test.rb:2. Is it finished? Then take status: off at " \
                           "main.rb:24.\n      Questions along its way: 1."
    refute_match(/said to be done|names it yet|Drafts|on test files/, named, "nothing left unnamed, and no draft named")
  end

  def test_cases_by_how_far_their_actions_stand_and_the_questions_that_hold_them
    cases = [["take.owner.allowed", "test/take_test.rb:2"], ["look.clerk.allowed", "test/look_test.rb:3"],
             ["count.owner.allowed", "test/count_test.rb:4"], ["cancel.owner.open.allowed", "test/cancel_test.rb:5"],
             ["take.owner.outside.refused", "test/take_test.rb:6"], ["foo.owner.allowed", "test/x_test.rb:7"],
             ["take.ghost.allowed", "test/x_test.rb:8"], ["count.clerk.allowed", "spec/count_spec.rb:9"]]
    answer = shop.covered_by(found(cases:)).lines(chomp: true)
    from = answer.index { it.start_with?("Permission cases") }
    assert_equal <<~TEXT.lines(chomp: true), answer[from..]
      Permission cases: 12 cases of 7 actions; the test files read name 4.
        of scenarios the system does: 4 cases of 2 actions; the test files read name 2. An open question
            holds 2 cases of 1 action: no test is expected until the owner answers.
          :take  1/2  not named in them: take.clerk.allowed
          :look  1/2  held by a question; named at test/look_test.rb:3
        of scenarios in progress: 2 cases of 1 action; the test files read name 0.
          No test file that was read names a case of 1 action (2 cases): :pay. To list them:
            vademecum cases pay
        of no scenario: 2 cases of 2 actions; the test files read name 1.
          :count  1/2  not named in them: count.owner.refused
        of drafts only: 4 cases of 2 actions; the test files read name 1, though the owner has not agreed
            to the drafts.
          :cancel  1/3  named at test/cancel_test.rb:5
        on test files, and no case of the spec:
          count.owner.allowed at test/count_test.rb:4: the spec says count.owner.refused.
          take.owner.outside.refused at test/take_test.rb:6.
          To list the cases of :take:
            vademecum cases take
      #{NAMELESS}
      #{LAST}
    TEXT
    held = shop.covered_by(found(cases: [*%w[look.clerk.allowed look.owner.allowed].map { [it, "t/a_test.rb:1"] },
                                         *(2..5).map { ["look.clerk.allowed", "t/a_test.rb:#{it}"] }]))
    assert_includes held, "    :look  2/2  held by a question; named at t/a_test.rb:1, t/a_test.rb:2, t/a_test.rb:3 " \
                          "and 2 more\n", "one row for a held action, with its places"
    all = shop.covered_by(found(cases: %w[take.owner.allowed take.clerk.allowed].map { [it, "t/x_test.rb:1"] }))
    assert_includes all.lines, "    :take  2/2\n", "every case named: the count alone"
    refute_includes all, "of drafts only", "drafts only when a test file names one of their cases"
  end

  # What was found and not read is said with its places, and the rows below speak only of the files read; documents
  # in test directories are counted, and a name on them is no test's.
  def test_what_was_found_and_not_read_is_said_in_the_first_row
    passed = { document: %w[test/a.md test/b.md], large: %w[test/big_test.rb], binary: (1..7).map { "t/#{it}_test.rb" },
               unreadable: %w[test/locked/], link: %w[test], project: %w[lib/other/] }
    assert_equal <<~TEXT.chomp, shop.covered_by(found(passed:, looked: 40, read: 9)).lines.first(6).join.chomp
      Looked at 40 files and directories under the current directory and read 9 test files. Passed over: 2
          documents or reports in test directories. Not read: 1 file over 1 MB at test/big_test.rb; 7
          files with a zero byte (binary, or UTF-16) at t/1_test.rb, t/2_test.rb, t/3_test.rb,
          t/4_test.rb, t/5_test.rb and 2 more; 1 file or directory that cannot be read at test/locked/; 1
          link not followed at test; 1 other project at lib/other/.
      A name on a file that was not read is not counted below.
    TEXT
    one = shop.covered_by(found(passed: { document: %w[test/a.md] }, read: 1))
    head = one.lines.first(2).join.gsub(/\s+/, " ")
    assert head.end_with?("Passed over: 1 document or report in a test directory. "), one
    refute_includes one, "not counted", "a document is no test file"
    alone = shop.covered_by(found(read: 0, looked: 1, passed: { large: %w[a_test.rb] }, alone: true))
    assert_includes alone.gsub(/\n +/, " "), "Looked at 1 file or directory under the current directory for files below"
    assert_includes alone.gsub(/\n +/, " "), "*.feature. The spec is one file here, so the files next to it are not " \
                                             "read as test files. Not read: 1 file over"
  end

  def test_the_answer_fits_and_says_no_more_than_the_tool_knows
    answers = [found(read: 0), found(scenarios: [[:sell, "a_test.rb:1"]], cases: [["take.owner.allowed", "a.rb:2"]])]
      .map { shop.covered_by(it) }
    answers.each do |answer|
      rows = answer.lines(chomp: true)
      assert rows.all? { it.size <= Vademecum::Book::WIDE && !it.end_with?(" ") }, answer
      refute_match(/\btested\b|\bmissing\b|(?<!vademecum )\bcovered\b/i, answer.sub(LAST, ""))
      refute_match(/\bpass(es|ed)?\b/, answer.sub(LAST, "").gsub("Passed over", ""))
      assert answer.end_with?(LAST)
    end
  end

  # The walk, without a spec

  def test_what_makes_a_test_file_and_what_is_never_entered
    read = %w[test/a_test.rb test/system/reports/monthly_test.rb test/build/pipeline_test.rb spec/vendor/orders_spec.rb
              spec/models/coverage/plan_spec.rb shop/tests.py shop/test.py shop/tests/test_views.py src/cart.test.ts
              src/app.spec.ts pkg/pay/pay_test.go src/test/java/GetPaidTest.java AppTests/PayTests.swift
              features/pay.feature cypress/e2e/pay.cy.ts e2e/checkout.ts __tests__/cart.js playwright/pay.ts
              specs/pay.yml tests/cases.csv app/models/ab_test.rb test/vademecum/cases_test.rb bin/x_test.rb
              spec/fixtures/shop/vademecum_test.rb]
    skipped = %w[src/latest.js src/features/cart/slice.ts reports/test/x_test.rb build/x_test.rb
                 vendor/gem/test/x_test.rb node_modules/dep/test/x.test.js packages/a/node_modules/dep/test/x.test.js
                 .hidden/test/x_test.rb
                 env/lib/python3.12/site-packages/numpy/tests/test_x.py test/__pycache__/test_x.py
                 test/__snapshots__/a.test.js test-results/x_test.rb test/.cache/x_test.rb other/test/x_test.rb
                 nested/test/x_test.rb vademecum/x_test.rb docs/tasks.md lib/out.test.js.map src/it/java/GetPaidIT.java
                 pkg/pay/testdata/cases.yaml Tests/AppTests/PayFlow.swift t/basic.t src/invoice.rs spec/TODO.md
                 e2e/package-lock.json test/Gemfile.lock]
    (read + skipped).each { write(it, "# scenario :seen\n") }
    write("other/.git", "gitdir: ../.git/modules/other\n")   # a submodule: another project
    write("nested/vademecum/main.rb", "product :nested, \"another project\"\n")
    write("test/fixtures/repo/.git/HEAD", "ref: refs/heads/main\n")   # a repository, also in a test directory
    write("test/fixtures/repo/x_test.rb", "# scenario :seen\n")
    write("spec/fixtures/shop/vademecum/main.rb", "product :shop, \"a fixture, in a test directory\"\n")
    write("bin/vademecum", "#!/bin/sh\n")   # a file of that name holds no project
    walked = walk
    assert_equal read.sort, walked.scenarios.map(&:file).sort
    assert_equal read.size + 1, walked.read, "and spec/fixtures/shop/vademecum/main.rb, which names nothing"
    assert_equal({ document: %w[e2e/package-lock.json spec/TODO.md test/Gemfile.lock],
                   project: %w[nested/ other/ test/fixtures/repo/] }, walked.passed,
                 "the documents of test directories, and the other projects")
    assert_equal walked, walk, "the same walk twice"
    assert_equal walked.scenarios.map(&:file), walked.scenarios.map(&:file).sort_by { it.split("/") }, "sorted"
  end

  def test_a_linked_root_is_resolved_and_a_link_or_a_pipe_is_no_file
    write("test/a_test.rb", "# scenario :seen\n")
    File.symlink(File.join(project, "test", "a_test.rb"), File.join(project, "test", "linked_test.rb"))
    File.symlink(project, File.join(project, "test", "loop"))
    File.symlink(File.join(project, "test"), File.join(project, "spec"))
    File.mkfifo(File.join(project, "test", "pipe_test.rb"))
    linked = File.join(@dir, "linked")
    File.symlink(project, linked)
    File.symlink(File.join(project, "test", "a_test.rb"), File.join(project, "linked.rb"))   # not named like a test
    write("src/plain.rb", "")
    File.symlink(File.join(project, "test", "a_test.rb"), File.join(project, "src", "x_test.rb"))   # named like one
    walked = Timeout.timeout(20) { walk }   # a pipe that were opened would wait for ever
    assert_equal [["test/a_test.rb", 1]], walked.scenarios.map { [it.file, it.line] }
    assert_equal({ link: %w[spec src/x_test.rb test/linked_test.rb test/loop] }, walked.passed,
                 "a link in a test directory, or named like one or like a test file, is said")
    assert_equal walked, Tests.walk(linked, File.join(linked, "vademecum")), "a root reached through a link"
  end

  def test_large_binary_and_unreadable_files_are_passed_over_and_counted
    marker = "# scenario :seen\n"
    write("test/big_test.rb", marker + ("x" * Tests::LARGEST))
    write("test/utf16_test.rb", marker.encode("UTF-16LE"))
    write("src/huge.test.js", marker + ("x" * Tests::LARGEST))   # a test file by its name: counted too
    write("test/fine_test.rb", "#{"x" * (Tests::SNIFF + 10)}\0\n#{marker}")   # a zero byte past the first 8 KB
    write("test/locked_test.rb", marker)
    write("locked/x_test.rb", marker)
    walked = with_locked(%w[test/locked_test.rb locked]) { walk }
    assert_equal ["test/fine_test.rb"], walked.scenarios.map(&:file)
    expected = { large: %w[src/huge.test.js test/big_test.rb], binary: %w[test/utf16_test.rb] }
    expected[:unreadable] = %w[locked/ test/locked_test.rb] unless Process.uid.zero?   # root reads every file
    assert_equal expected, walked.passed
  end

  # A root whose path is not ASCII is the root, and is not walked as one of its own entries.
  def test_a_root_whose_path_is_not_ascii
    root = File.join(@dir, "żółw", "projekt-ą")
    FileUtils.mkdir_p(File.join(root, "vademecum"))
    FileUtils.mkdir_p(File.join(root, "test"))
    File.write(File.join(root, "test", "a_test.rb"), "# scenario :sell\n")
    walked = Tests.walk(root, File.join(root, "vademecum"))
    assert_equal [[["test/a_test.rb", 1]], {}, 4], [walked.scenarios.map { [it.file, it.line] }, walked.passed,
                                                   walked.looked]
    refute_includes shop.covered_by(walked), @dir, "no absolute path"
  end

  # A name that is not valid UTF-8 (Latin-1, here) is made valid where the place is made: no crash, wherever it stands.
  def test_a_file_name_that_is_not_utf8_is_made_valid
    write("docs/caf\xE9/notes.txt".b, "-\n")
    write("test/caf\xE9_test.rb".b, "# scenario :seen\n# book.owner.allowed\n")
    write("test/zapłać_test.rb", "# scenario :seen\n")
    walked = walk
    assert_equal ["test/caf\uFFFD_test.rb", "test/zapłać_test.rb"], walked.scenarios.map(&:file)
    assert [*walked.scenarios, *walked.cases].all? { it.file.encoding == Encoding::UTF_8 && it.file.valid_encoding? }
    assert_includes shop.covered_by(walked), "scenario :seen at test/caf\uFFFD_test.rb:1 and test/zapłać_test.rb:1."
  end

  # The two markers, on small invented test files of many technologies

  def test_the_markers_in_the_test_files_of_many_technologies
    SAMPLES.each { |file, text| write("test/#{file}", text) }
    walked = walk
    found = [*walked.scenarios.map { [it, ":#{it.name}"] }, *walked.cases.map { [it, it.name] }]
            .sort_by { |marker, said| [marker.line, said] }.group_by { it.first.file.delete_prefix("test/") }
    assert_equal MARKERS, found.transform_values { |all| all.map { "#{it[0].line} #{it[1]}" }.join("; ") }
  end

  # What the answer makes of them on the accounting example: a token that is not a case of the spec is said only when
  # it starts with an action and an actor or role of the spec; a renamed scenario and badly spaced code alike are
  # worded as a place.
  def test_what_the_answer_makes_of_them
    SAMPLES.each { |file, text| write("test/#{file}", text) }
    FileUtils.cp(ACCOUNTING, File.join(project, "vademecum", "main.rb"))
    code, answer, err = ask("covered")
    assert_equal [0, ""], [code, err]
    rows = answer.lines(chomp: true)
    ["On test files, and no scenario of the spec:", "  scenario :fallback at test/PaidTest.java:6.",
     "  scenario :get_paid_twice at test/ruby_minitest_test.rb:8. Did you mean :get_paid?",
     "    :send           3/3", "  on test files, and no case of the spec:"].each { assert_includes rows, it }
    answer = answer.gsub(/\n +/, " ")
    ["Looked at 16 files and directories under the current directory and read 13 test files.",
     ":issue          1/3  not named in them: issue.owner.outside.refused",
     ":book           3/4  held by a question; named at test/cases.csv:3, test/cases.yml:5, test/paid_test.go:3 and " \
     "10 more", "book.owner.allowed at test/cases.json:1 and test/ruby_minitest_test.rb:24: the spec says " \
     "book.owner.refused."].each { assert_includes answer, it }
    %w[xbook invoice.book res.body wystaw_fakturę].each { refute_includes answer, it, "not a name of this spec" }
  end

  # End to end, through the command line

  def test_a_project_with_tests_in_ruby_python_typescript_and_a_yaml_table
    FileUtils.cp(ACCOUNTING, File.join(project, "vademecum", "main.rb"))
    write("test/scenarios/get_paid_test.rb", "# scenario :get_paid\nclass GetPaidTest < IntegrationTest\nend\n")
    write("test/permissions_test.rb", <<~RUBY)
      class PermissionsTest < ActionDispatch::IntegrationTest
        test "issue.owner.allowed" do; end
        test "issue.owner.outside.refused" do; end
        test "book.owner.allowed" do; end   # the spec says the owner may not book
      end
    RUBY
    write("tests/test_send.py", %(@pytest.mark.parametrize("c", ["send.owner.allowed", "send.accountant.refused"])\n))
    write("web/src/mark_paid.test.ts", %(test("mark_paid.owner.allowed", () => {});\n))
    write("spec/cases.yml", "- draft_invoice.owner.allowed\n- draft_invoice.accountant.refused\n")
    write("node_modules/dep/test/x_test.js", "// scenario :open_the_books\n")
    write("docs/tasks.md", "- scenario :change_accountant\n")
    code, out, err = ask("covered")
    assert_equal [0, ""], [code, err]
    assert_equal <<~TEXT, out
      Looked at 16 files and directories under the current directory and read 5 test files.
      Scenarios the system does (no status:): 3; the test files read name 1.
        :get_paid — named at test/scenarios/get_paid_test.rb:1
        said to be done, and no test file that was read names it: :open_the_books, :change_accountant
      Permission cases: 27 cases of 9 actions; the test files read name 7.
        of scenarios the system does: 27 cases of 9 actions; the test files read name 7. An open question
            holds 4 cases of 1 action: no test is expected until the owner answers.
          :draft_invoice  2/3  not named in them: draft_invoice.owner.outside.refused
          :issue          2/3  not named in them: issue.accountant.refused
          :send           2/3  not named in them: send.owner.outside.refused
          :mark_paid      1/3  not named in them: mark_paid.owner.outside.refused,
              mark_paid.accountant.refused
          No test file that was read names a case of 4 actions (11 cases): :create_company,
              :let_in_accountant, :let_out_accountant, :add_customer. To list them:
            vademecum cases ACTION
        on test files, and no case of the spec:
          book.owner.allowed at test/permissions_test.rb:4: the spec says book.owner.refused.
      Cases without a name the tool can look for: 1 left to a reading. To list them:
            vademecum cases
      #{LAST}
    TEXT
    [["./vademecum"], ["vademecum/"], [File.join(project, "vademecum")]].each do
      assert_equal [code, out, err], ask("covered", *it), it.first
    end
    refute_includes out, @dir, "no absolute path"
  end

  def test_a_spec_that_does_not_stand_in_the_current_directory_and_a_project_without_tests
    FileUtils.cp(ACCOUNTING, File.join(project, "vademecum", "main.rb"))
    write("test/a_test.rb", "# scenario :get_paid\n")
    spec = File.join(project, "vademecum")
    FileUtils.cp_r(spec, File.join(project, "sub"))
    { ["../vademecum", File.join(project, "test")] => "the spec ../vademecum does not stand directly in the current " \
                                                      "directory, so the tool does not know which project's tests " \
                                                      "are its. Run this at the root of the project: vademecum " \
                                                      "covered\n",
      ["./project/vademecum", @dir] => "Run this from the directory that holds the spec's directory: vademecum " \
                                       "covered\n",
      ["./vademecum/main.rb", project] => "Give the spec's directory as DIR (./vademecum), or no DIR.",
      ["sub/main.rb", project] => "Give the spec's directory as DIR (./sub).",
      [".", spec] => "the spec is the current directory itself",
      [spec, spec] => "the spec is the current directory itself",
      ["./main.rb", spec] => "Test files read: 0. Looked at 2 files and directories under the current directory for" }
      .each do |(dir, here), said|
        code, out = ask("covered", dir, here:)
        assert_equal 0, code
        assert_includes out.lines.first(4).join.gsub(/\n +/, " "), said
      end
    FileUtils.rm_r(%w[test sub].map { File.join(project, it) })
    code, out = ask("covered")
    assert_equal 0, code
    assert out.start_with?("Test files read: 0. Looked at 2 files and directories under the current directory"), out
  end

  # Under the C locale, usual in containers and CI, the names of files come as bytes: a place that is not ASCII is
  # printed as it stands, in every kind of row.
  def test_under_the_c_locale_a_place_that_is_not_ascii_is_printed
    FileUtils.cp(ACCOUNTING, File.join(project, "vademecum", "main.rb"))
    write("test/płatności/zapłata_test.rb", "# scenario :get_paid\n# scenario :get_payd\n# book.owner.allowed\n")
    env = { "LC_ALL" => "C", "LANG" => nil, "LC_CTYPE" => nil, "LANGUAGE" => nil }
    out, err, status = Open3.capture3(env, RbConfig.ruby, File.join(ROOT, "lib", "vademecum", "cli.rb"), "covered",
                                      chdir: project)
    assert_equal [0, ""], [status.exitstatus, err]
    out = out.force_encoding(Encoding::UTF_8)
    ["  :get_paid — named at test/płatności/zapłata_test.rb:1\n",
     "  scenario :get_payd at test/płatności/zapłata_test.rb:2. Did you mean :get_paid?\n",
     "    book.owner.allowed at test/płatności/zapłata_test.rb:3: the spec says book.owner.refused.\n"]
      .each { assert_includes out, it }
  end

  # A spec of one file in the current directory: the tests below are read, the files beside it are not, the spec
  # among them, whatever its name.
  def test_a_spec_of_one_file_reads_the_tests_below_and_not_the_files_beside_it
    FileUtils.rm_r(File.join(project, "vademecum"))
    write("shop_spec.rb", SHOP)
    write("app.rb", "# scenario :close_day\n")
    write("app_test.rb", "# scenario :close_day\n")
    write("test/sell_test.rb", "# scenario :sell\n")
    code, out, err = ask("covered", "./shop_spec.rb")
    assert_equal [0, ""], [code, err]
    assert out.gsub(/\n +/, " ").start_with?("Looked at 7 files and directories under the current directory and read " \
                                             "1 test file. The spec is one file here, so the files next to it are not " \
                                             "read as test files.\n"), out
    assert_includes out, "  :sell — named at test/sell_test.rb:1\n"
    assert_includes out, "  no test file that was read names it yet: :get_paid, :close_day\n", "not from the spec"
  end

  # The tests are found, not given: a directory of tests in place of DIR is a spec that does not load, as before.
  def test_a_directory_of_tests_is_no_spec
    FileUtils.cp(ACCOUNTING, File.join(project, "vademecum", "main.rb"))
    write("test/permissions_test.rb", "class PermissionsTest < Minitest::Test\nend\n")
    assert_equal [1, "", "The spec does not load:\npermissions_test.rb:1: this is not a spec file: none of its " \
                         "statements starts with a word of the vocabulary, and no file was run. Every .rb file under " \
                         "the directory given must be a spec file: take this file out, or give the directory of the " \
                         "spec (usually vademecum/)\n"], ask("covered", "test/")
    code, _, err = ask("covered", "test")
    assert_equal 2, code
    assert_includes err, "write it with a slash: vademecum covered ./test"
  end

  # The same facts as records, under covered in the document of data

  def test_data_says_what_was_looked_at_and_what_was_passed_over
    passed = { document: %w[test/a.md], large: %w[test/big_test.rb], project: %w[lib/other/] }
    data = JSON.parse(shop.data(found(passed:, looked: 40, read: 9, alone: true)))["covered"]
    assert_equal %w[looked read alone away not_read scenarios actions strangers nameless], data.keys
    assert_equal [40, 9, true, nil], data.values_at("looked", "read", "alone", "away")
    assert_equal({ "document" => %w[test/a.md], "large" => %w[test/big_test.rb], "binary" => [], "unreadable" => [],
                   "link" => [], "project" => %w[lib/other/] }, data["not_read"])
    away = JSON.parse(shop.data(Tests.away("../shop", :within, "./shop")))["covered"]
    assert_equal [0, 0, { "given" => "../shop", "why" => "within", "instead" => "./shop" }],
                 away.values_at("looked", "read", "away")
  end

  def test_data_says_which_test_names_each_scenario_and_each_case
    scenarios = [[:sell, "test/a_test.rb:1"], [:sell, "test/b_test.rb:9"], [:sel, "test/a_test.rb:5"],
                 [:take, "test/a_test.rb:6"], [:paid, "test/a_test.rb:7"]]
    cases = [["look.clerk.allowed", "test/look_test.rb:3"], ["count.owner.allowed", "test/count_test.rb:4"],
             ["take.owner.outside.refused", "test/take_test.rb:6"], ["foo.owner.allowed", "test/x_test.rb:7"]]
    data = JSON.parse(shop.data(found(scenarios:, cases:)))["covered"]
    by   = data["scenarios"].to_h { [it["name"], it] }
    assert_equal({ "name" => "sell", "status" => "done", "usable" => true,
                   "named_at" => [{ "file" => "test/a_test.rb", "line" => 1 }, { "file" => "test/b_test.rb", "line" => 9 }],
                   "at" => { "file" => "main.rb", "line" => 14, "last_line" => 17 } }, by["sell"])
    assert_equal [["walk-in", false, "done"], ["get_paid", true, "in_progress"], ["refund_order", true, "draft"]],
                 by.values_at("walk-in", "get_paid", "refund_order").map { it.values_at("name", "usable", "status") }
    actions = data["actions"].to_h { [it["name"], it] }
    look = actions["look"]
    assert_equal ["done", ["May a clerk see what an order cost?"]], [look["standing"], look["held_by"].map { it["text"] }]
    assert_equal [["look.owner.allowed", "owner", true, []],
                  ["look.clerk.allowed", "clerk", true, [{ "file" => "test/look_test.rb", "line" => 3 }]]],
                 look["cases"].map { it.values_at("name", "who", "allowed", "named_at") }
    assert_equal %w[done done in_progress draft draft none none],
                 actions.values_at("take", "look", "pay", "give_back", "cancel", "count", "tip-in").map { it["standing"] }
    assert_equal [[1, 0], [0, 2]], actions.values_at("give_back", "tip-in").map { it.values_at("readings", "unusable") }
    assert_equal({ "readings" => 1, "unusable" => 2 }, data["nameless"])
    strangers = data["strangers"]
    assert_equal [["sel", nil, "sell"],
                  ["take", { "sort" => "action", "entity" => nil, "at" => { "file" => "main.rb", "line" => 8, "last_line" => 8 } }, nil],
                  ["paid", { "sort" => "state", "entity" => "order", "at" => { "file" => "main.rb", "line" => 5, "last_line" => 5 } }, nil]],
                 strangers["scenarios"].map { it.values_at("name", "known", "near") }
    assert_equal [["count.owner.allowed", "count", "count.owner.refused"], ["take.owner.outside.refused", "take", nil]],
                 strangers["cases"].map { it.values_at("name", "action", "instead") }, "what is no case's name is not said"
  end

  # A spec taken out of its project, as a tool does to compare two versions of it: wherever it is asked from.
  def test_data_of_a_spec_that_stands_alone_names_no_test_and_is_no_error
    alone = File.join(@dir, "alone")
    FileUtils.mkdir_p(File.join(alone, "vademecum"))
    FileUtils.cp(ACCOUNTING, File.join(alone, "vademecum", "main.rb"))
    [[[], alone], [["./vademecum"], alone], [["."], File.join(alone, "vademecum")],
     [[File.join(alone, "vademecum")], ROOT]].each do |args, here|
      code, out, err = ask("data", *args, here:)
      assert_equal [0, ""], [code, err], here
      covered = JSON.parse(out)["covered"]
      assert_equal 0, covered["read"]
      assert_empty covered["scenarios"].flat_map { it["named_at"] } + covered["strangers"].values.flatten
      assert_empty covered["actions"].flat_map { |action| action["cases"].flat_map { it["named_at"] } }
    end
  end

  def test_data_reads_the_tests_of_the_project_as_covered_does
    FileUtils.cp(ACCOUNTING, File.join(project, "vademecum", "main.rb"))
    write("test/a_test.rb", "# scenario :get_paid\n# issue.owner.allowed\n")
    code, out, err = ask("data")
    assert_equal [0, ""], [code, err]
    covered = JSON.parse(out)["covered"]
    assert_equal 1, covered["read"]
    assert_equal [{ "file" => "test/a_test.rb", "line" => 1 }],
                 covered["scenarios"].find { it["name"] == "get_paid" }["named_at"]
  end

  # covered NAME… reads no file and answers as it did before covered read the tests: the share, by area, by journey.
  def test_with_names_given_the_answer_is_as_before
    FileUtils.cp(ACCOUNTING, File.join(project, "vademecum", "main.rb"))
    write("test/a_test.rb", "# scenario :open_the_books\n# scenario :get_paid\n# scenario :change_accountant\n")
    assert_equal [0, <<~TEXT, ""], ask("covered", "open_the_books", "get_paid")
      Scenarios covered: 2 of 3 (67%).
        without an area: 2/3
      Journeys:
      Not covered: :change_accountant
    TEXT
    assert_equal [0, <<~TEXT, ""], ask("covered", "open_the_books", "get_paid", "change_accountant"), "nothing is left to name"
      Scenarios covered: 3 of 3 (100%).
        without an area: 3/3
      Journeys:
    TEXT
    names = %w[ask_bot bot_reports read_conversation post_message boost_message]
    assert_equal [0, <<~TEXT, ""], ask("covered", *names, File.join(ROOT, "examples", "campfire"))
      Scenarios covered: 5 of 24 (21%).
        :bots: 2/2
        :conversation: 3/3
        :identity: 0/6
        :notifications: 0/2
        :rooms: 0/4
        without an area: 0/4
        :search: 0/1
        :setup: 0/2
      Journeys:
        :from_install_to_first_chat: missing :first_run, :invite_people
        :an_ordinary_day: missing :sign_in_with_password, :get_notified, :start_direct_conversation, :find_message
      Not covered: #{NOT_COVERED}
    TEXT
    assert_equal [2, "", ":book.owner.refused is not a scenario.\nThe spec does not know it. Do not guess and do not " \
                         "add it yourself: ask the owner of the spec.\n"], ask("covered", "book.owner.refused")
  end

  # The answer from the tests, the one from names given and the document of data count from one place, so whatever the
  # tests name, the three say the same: which scenarios are named, how many, and which are not.
  def test_names_given_the_tests_and_data_never_disagree
    book = Vademecum.load(File.join(ROOT, "examples", "campfire"))
    all  = book.names(:scenario)
    [[], all.first(1), all.first(5), all.last(4) + all.first(1), all, all.first(2) * 2].each do |names|
      tests = found(scenarios: names.map { [it, "test/a_test.rb:1"] })
      named = JSON.parse(book.data(tests))["covered"]["scenarios"].reject { it["named_at"].empty? }.map { it["name"] }
      given = book.covered(*names)
      left  = given[/^Not covered: (.*)$/, 1].to_s.scan(/:(\w+)/).flatten
      assert_equal named, all.map(&:to_s) - left
      assert_equal "Scenarios covered: #{named.size} of #{all.size}", given[/\A[^(]+/].strip
      assert_equal [named.size, all.size], given.scan(%r{^  \S.*: (\d+)/(\d+)$}).map { it.map(&:to_i) }.transpose.map(&:sum)
      told = book.covered_by(tests)[/^Scenarios the system does \(no status:\): #{all.size}; the test files read name (\d+)/, 1]
      assert_equal named.size, told.to_i, "every scenario of Campfire is one the system does"
    end
  end

  private
    # The invented shop, loaded once per test.
    def shop
      @shop ||= File.join(@dir, "shop").then do |dir|
        FileUtils.mkdir_p(dir)
        File.write(File.join(dir, "main.rb"), SHOP)
        Vademecum.load(dir)
      end
    end

    # What a walk hands over, with the markers given as [name, "file:line"].
    def found(scenarios: [], cases: [], read: 3, looked: 20, passed: {}, alone: false)
      mark = ->((name, at)) { Tests::Marker.new(name:, file: at[/\A[^:]+/], line: Integer(at[/\d+\z/])) }
      Tests::Found.new(looked:, read:, passed:, scenarios: scenarios.map(&mark), cases: cases.map(&mark), alone:,
                       away: nil)
    end

    # A scratch project with an empty spec directory; its files are written with write.
    def project = File.join(@dir, "project").tap { FileUtils.mkdir_p(File.join(it, "vademecum")) }
    def walk    = Tests.walk(project, File.join(project, "vademecum"))

    def write(path, text)
      File.join(project, path).then do |file|
        FileUtils.mkdir_p(File.dirname(file))
        File.binwrite(file, text)
      end
    end

    # The files and directories given cannot be read while the block runs.
    def with_locked(paths)
      full = paths.map { File.join(project, it) }
      full.each { File.chmod(0, it) }
      yield
    ensure
      full&.each { File.chmod(0o755, it) }
    end

    # The command line in this process, as if started in the directory here: [exit code, out, err].
    def ask(*args, here: project)
      out, err = StringIO.new, StringIO.new
      [Vademecum::CommandLine.run(args, here:, out:, err:), out.string, err.string]
    end
end
