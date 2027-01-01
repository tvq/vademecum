# frozen_string_literal: true

# The command line. The launcher finds a Ruby that can run vademecum, starts it without RubyGems and with text taken as
# UTF-8, installs nothing and tells mise not to install; the program refuses a Ruby that is too old in words a reader
# can act on; arguments and exit codes pass through untouched; the directory of the spec is optional.
# The launcher runs with a PATH that holds only stubs written here, so the real mise and ruby are never asked. The
# program asked in this process gets a cache and a temporary directory of the test's own, so no page is written into
# the user's.
# Run: ruby test/cli_test.rb   (TMPDIR decides where the files go; the file starts some 90 child processes)

require "minitest/autorun"
require "digest"
require "fileutils"
require "json"
require "open3"
require "pathname"
require "prism"
require "rbconfig"
require "stringio"
require "tmpdir"
require_relative "../lib/vademecum"
require_relative "../lib/vademecum/command_line"

class CliTest < Minitest::Test
  ROOT     = File.expand_path("..", __dir__)
  LAUNCHER = File.join(ROOT, "bin", "vademecum")
  PROGRAM  = File.join(ROOT, "lib", "vademecum", "cli.rb")
  EXAMPLE  = File.join(ROOT, "examples", "accounting")
  RUBY     = RbConfig.ruby   # the Ruby this test runs on: every stub hands over to it
  NO_GEMS  = "--disable-gems"   # how the launcher starts Ruby: without RubyGems, which only a Prism that is a gem needs
  UTF8     = %w[-E UTF-8]       # and with text taken as UTF-8, whatever the locale
  LOADS    = "The spec loads and is consistent"
  CANNOT   = "vademecum cannot run here"
  NEEDS    = "#{CANNOT}: it needs Ruby 3.4 or newer"
  SETUP    = ["mise install ruby@4.0", "put a Ruby 3.4 or newer on the path", "not a mistake in the spec or in vademecum"]
  NO_AUTO  = /\bMISE_NOT_FOUND_AUTO_INSTALL=["']?false\b/
  SKETCH   = Vademecum::CommandLine::SKETCH   # the command that prints the drawings as plain text
  CASES    = Vademecum::CommandLine::CASES    # the command that lists the permission cases
  PAGE     = Vademecum::CommandLine::PAGE     # the command that writes the spec as one HTML page
  NOW      = Time.new(2026, 12, 18, 11, 40)   # when the program asked here believes it runs
  # A small spec with a place, a thing with states, a scenario and a thing outside the place.
  NOTES = <<~RUBY
    product :notes, "a team's notes"
    actor :writer, "somebody who writes notes"
    place :board, "a board where notes hang" do
      accessed_by :writer, through: :seat
    end
    define :seat, "a seat at the board", in: :board, of: :writer
    define :profile, "what a writer tells about themselves", of: :writer
    define :note, "a note", in: :board do
      states draft: "a draft", published: "published"
    end
    action :open_board, "to set up a board", creates: :board, by: :writer do
      effect "whoever sets up the board gets a seat", creates: :seat
    end
    action :write, "to write a note", creates: :note, by: :writer
    action :publish, "to publish a note", changes: :note, from: :draft, to: :published, by: :writer
    scenario :share, :writer, "to share a thought" do
      step :writer, :open_board
      step :writer, :write
      step :writer, :publish
    end
  RUBY

  # A prism.rb that does not load without RubyGems, as where Prism is a gem that comes with Ruby.
  PRISM_AS_A_GEM = <<~RUBY
    raise LoadError, "cannot load such file -- prism" unless defined?(Gem::Specification)
    $LOAD_PATH.delete(__dir__)
    require "prism"
  RUBY

  def setup    = @dir = Dir.mktmpdir("vademecum-cli")
  def teardown = FileUtils.remove_entry(@dir)

  # The launcher: which Ruby

  def test_the_launcher_takes_the_ruby_4_0_that_mise_has
    mise_ruby = File.join(@dir, "mise-ruby")
    ruby_stub(File.join(mise_ruby, "bin"), "mise")
    mise_stub(mise_ruby)
    out, err, status = launch("check", EXAMPLE, path: [stubs])
    assert_equal 0, status.exitstatus, err
    assert_includes out, LOADS
    assert_equal "mise", called.first, "the Ruby 4.0 of mise goes first, before ruby on the path"
    assert_equal ["mise", NO_GEMS, *UTF8, File.realpath(PROGRAM), "check", EXAMPLE], called, "without RubyGems"
    assert_equal ["mise"], starts, "Ruby starts once: nothing is tried before it"
    assert_equal "/\nwhere ruby@4.0\n", File.read(File.join(@dir, "mise-asked")),
                 "mise is asked from / so that the project's own mise configuration plays no part"
    assert_match NO_AUTO, exported("mise"), "the launcher tells mise not to install"
    assert_match NO_AUTO, exported("ruby-mise"), "and hands that on to what it starts"
  end

  def test_a_ruby_4_0_of_mise_that_does_not_start_leaves_it_to_the_ruby_on_the_path
    mise_ruby, bin = File.join(@dir, "mise-ruby"), File.join(@dir, "stubs")
    stub(File.join(mise_ruby, "bin"), "ruby", <<~SH)   # what the loader says when a library changed under that Ruby
      echo "ruby: error while loading shared libraries: libyaml-0.so.2: cannot open shared object file" >&2
      exit 127
    SH
    mise_stub(mise_ruby)
    broken = "#{CANNOT}: the Ruby 4.0 that mise has installed (#{mise_ruby}/bin/ruby) does not start, and "
    again  = "not a mistake in the spec or in vademecum: install that Ruby again with mise, or put a Ruby 3.4 or newer"

    out, err, status = launch("check", EXAMPLE, path: [stubs])
    assert_equal 0, status.exitstatus, err
    assert_includes out, LOADS
    assert_equal "path", called.first

    stub(bin, "ruby", "exit 1")   # a ruby on the path that does not start either
    out, err, status = launch("check", EXAMPLE, path: [bin])
    assert_equal [69, ""], [status.exitstatus, out], err
    ["#{broken}the ruby on the path (#{bin}/ruby) does not start", again].each { assert_includes err, it }

    File.delete(File.join(bin, "ruby"))   # no ruby on the path at all
    out, err, status = launch("check", EXAMPLE, path: [bin])
    assert_equal [69, ""], [status.exitstatus, out], err
    ["#{broken}there is no ruby on the path", again].each { assert_includes err, it }
  end

  def test_without_mise_the_ruby_on_the_path
    out, err, status = launch("check", EXAMPLE, path: [stubs])
    assert_equal 0, status.exitstatus, err
    assert_includes out, LOADS
    assert_equal "path", called.first
    assert_match NO_AUTO, exported("ruby-path"), "the ruby on the path, a shim of mise perhaps, is told it too"
  end

  def test_mise_without_ruby_4_0_leaves_it_to_the_ruby_on_the_path
    mise_stub(nil)
    out, err, status = launch("check", EXAMPLE, path: [stubs])
    assert_equal 0, status.exitstatus, err
    assert_includes out, LOADS
    assert_equal "path", called.first
    refute_includes err, "mise ERROR", "what mise says on the way is not the reader's business"
  end

  def test_mise_that_answers_nothing_leaves_it_to_the_ruby_on_the_path
    stub(File.join(@dir, "stubs"), "mise", "exit 0")   # no path at all, so not /bin/ruby either
    out, err, status = launch("check", EXAMPLE, path: [stubs])
    assert_equal 0, status.exitstatus, err
    assert_includes out, LOADS
    assert_equal "path", called.first
  end

  def test_no_ruby_at_all
    out, err, status = launch("check", EXAMPLE, path: [File.join(@dir, "empty").tap { FileUtils.mkdir_p(it) }])
    assert_equal [69, ""], [status.exitstatus, out]
    assert_operator err.lines.size, :<=, 2
    [NEEDS, "found none", *SETUP].each { assert_includes err, it }
  end

  def test_a_ruby_on_the_path_that_does_not_start
    ruby = File.join(@dir, "stubs", "ruby")
    stub(File.dirname(ruby), "ruby", %(echo "mise ERROR ruby@3.3.5 is not installed" >&2\nexit 1))   # a shim, say
    out, err, status = launch("check", EXAMPLE, path: [File.dirname(ruby)])
    assert_equal [69, ""], [status.exitstatus, out], "1 would read as: the spec does not load"
    assert_operator err.lines.size, :<=, 2
    ["#{CANNOT}: the ruby on the path (#{ruby}) does not start", *SETUP].each { assert_includes err, it }
    refute_includes err, "mise ERROR"
  end

  def test_the_ruby_settings_of_the_project_stay_out
    fake = File.join(@dir, "project-lib").tap { FileUtils.mkdir_p(it) }
    File.write(File.join(fake, "prism.rb"), %(raise LoadError, "the project's own prism.rb"\n))
    gemfile = File.join(@dir, "Gemfile").tap { File.write(it, %(ruby "3.3.5"\n)) }
    project = { "RUBYOPT" => "-rno_such_library", "RUBYLIB" => fake, "GEM_HOME" => @dir, "GEM_PATH" => @dir,
                "BUNDLE_GEMFILE" => gemfile, "RUBYGEMS_GEMDEPS" => gemfile }   # what bundle exec and others leave
    out, err, status = launch("check", EXAMPLE, path: [stubs], env: project)
    assert_equal 0, status.exitstatus, err
    assert_includes out, LOADS
    project.each_key { refute_match(/\b#{it}=/, exported("ruby-path"), it) }
  end

  # The launcher: its own place, arguments and exit codes

  def test_found_on_the_path_through_symlinks
    links, hop = File.join(@dir, "links"), File.join(@dir, "hop")
    FileUtils.mkdir_p([links, hop])
    File.symlink(LAUNCHER, File.join(hop, "vademecum"))   # an absolute link behind a relative one
    File.symlink(Pathname(File.join(hop, "vademecum")).relative_path_from(links).to_s, File.join(links, "vademecum"))
    out, err, status = launch("check", EXAMPLE, path: [links, stubs, tools], command: "vademecum")
    assert_equal 0, status.exitstatus, err
    assert_includes out, LOADS
  end

  def test_cdpath_does_not_lead_the_launcher_astray
    out, err, status = launch("check", EXAMPLE, path: [stubs], command: "bin/vademecum", chdir: ROOT,
                                                env: { "CDPATH" => ".:#{@dir}" })
    assert_equal 0, status.exitstatus, err
    assert_includes out, LOADS
  end

  def test_a_relative_dir_is_read_from_where_the_launcher_was_started
    # Not from the root of the tool, where the launcher looks for its own files: a cd leaking out would end there.
    out, err, status = launch("check", "accounting", path: [stubs], chdir: File.dirname(EXAMPLE))
    assert_equal 0, status.exitstatus, err
    assert_includes out, LOADS
  end

  def test_arguments_and_the_exit_code_pass_through
    spec = File.join(@dir, "my spec")
    FileUtils.mkdir_p(spec)
    File.write(File.join(spec, "main.rb"), %(product :notes, "a team's notes"\nactor :writer, "somebody who writes"\n))
    _, err, status = launch("about", "no such name", spec, path: [stubs])
    assert_equal 2, status.exitstatus, err
    assert_includes err, ":no such name is not a name in the spec"
    assert_equal ["path", NO_GEMS, *UTF8, File.realpath(PROGRAM), "about", "no such name", spec], called
  end

  # Bytes that are no UTF-8 are no name of any spec: an answer that says so, and never a backtrace.
  def test_an_argument_that_is_not_utf_8_is_a_name_the_spec_does_not_know
    [%W[about a\xFFb], %W[who \xFF], %W[may \xFF], %W[scenario \xFF], %W[covered \xFF], %W[cases \xFF], %W[page \xFF],
     %W[draw scenario \xFF], %W[draw states \xFF]].each do |args|
      _, err, status = capture(RbConfig.ruby, *UTF8, PROGRAM, *args, EXAMPLE)
      assert_equal 2, status.exitstatus, "#{args.inspect}: #{err}"
      assert_match(/\A:a?\uFFFDb? is not .*\.\nThe spec does not know it\./, err)
    end
    _, err, status = capture(RbConfig.ruby, *UTF8, PROGRAM, "draw", "/no/such\xFF")
    assert_equal [1, true], [status.exitstatus, err.start_with?("The spec does not load:")], err.scrub
  end

  # An empty name, as a variable of a script that is not set gives it, is seen in the message.
  def test_an_empty_name_is_shown_as_one
    { "" => ':""', ":" => ':""', " " => ':" "' }.each do |given, shown|
      [%w[about], %w[who], %w[covered], %w[draw scenario]].each do |command|
        _, err, status = capture(RbConfig.ruby, *UTF8, PROGRAM, *command, given, EXAMPLE)
        assert_equal 2, status.exitstatus, err
        assert err.start_with?("#{shown} is not a"), err
      end
    end
  end

  # A name with a line break is asked for as it is written, or with a space for the break, as every answer shows it.
  def test_a_name_with_a_line_break_is_found
    spec = File.join(@dir, "main.rb").tap { File.write(it, %(product :shop, "a shop"\nactor :"night\\nclerk", "sells"\n)) }
    ["night\nclerk", ":night \r\n clerk", "night clerk"].each do |name|
      out, err, status = capture(RbConfig.ruby, *UTF8, PROGRAM, "about", name, spec)
      assert_equal [0, ""], [status.exitstatus, err], name.inspect
      assert out.start_with?(":night clerk — actor (main.rb:2)\n"), out
    end
  end

  # Under the C locale, usual in containers and CI, Ruby would take the path of the spec and the names asked for as
  # bytes. Started by the launcher, it takes them as UTF-8: a spec in a directory whose name is not ASCII keeps its
  # lines, and a name that is not ASCII is found, or said to be unknown with the name that was meant.
  def test_under_the_c_locale_paths_and_names_that_are_not_ascii
    here = File.join(@dir, "półka").tap { FileUtils.mkdir_p(File.join(it, "vademecum")) }
    File.write(File.join(here, "vademecum", "main.rb"), NOTES + <<~RUBY)
      define :żółw, "a note that waits", in: :board
      rule :length, "how long a note may be", about: :note do
        formula ->(words:) { words * 2 }   # twice — for now
        example words: 1, gives: 2
      end
    RUBY
    bad = File.join(@dir, "zła półka").tap { FileUtils.mkdir_p(it) }
    File.write(File.join(bad, "main.rb"), %(product :notes, "a team's notes"\nrul :x, "a rule"\n))
    c = { "LC_ALL" => "C", "LANG" => nil, "LC_CTYPE" => nil, "LANGUAGE" => nil }
    line = NOTES.lines.size + 1
    formula = "formula ->(words:) { words * 2 }   # twice — for now   (main.rb:#{line + 2})\n"
    asked = { %w[about żółw] => [0, :out, ":żółw — define (main.rb:#{line})\n"],
              %w[about length] => [0, :out, formula],
              %w[about żółwik] => [2, :err, ":żółwik is not a name in the spec. Did you mean :żółw?\n"],
              ["check", bad] => [1, :err, "main.rb:2: there is no word rul. Did you mean rule?\n"] }
    asked.each do |args, (code, to, said)|
      out, err, status = launch(*args, path: [stubs], env: c, chdir: here)
      assert_equal code, status.exitstatus, "#{args.join(" ")}: #{err}"
      assert_includes({ out:, err: }.fetch(to), said, args.join(" "))
    end
  end

  # The version, where there is no spec too, is that of the program and of the plugin's manifest; the marketplace
  # entry carries none, so that the manifest's is the only one.
  def test_the_version
    out, err, status = launch("--version", path: [stubs])   # in @dir, which has no vademecum/
    assert_equal [0, ""], [status.exitstatus, err]
    manifest, marketplace = %w[plugin marketplace].map do
      JSON.parse(File.read(File.join(ROOT, ".claude-plugin", "#{it}.json"), encoding: Encoding::UTF_8))
    end
    assert_equal ["vademecum #{Vademecum::VERSION}\n", Vademecum::VERSION], [out, manifest["version"]]
    assert_equal [false], marketplace["plugins"].map { it.key?("version") }
  end

  def test_a_sketch_through_the_launcher
    out, err, status = launch(SKETCH, "scenario", "get_paid", EXAMPLE, path: [stubs])
    assert_equal 0, status.exitstatus, err
    assert_equal "#{Vademecum.load(EXAMPLE).sketch(:scenario, :get_paid)}\n", out
    out, err, status = launch(SKETCH, "states", "receipt", EXAMPLE, path: [stubs])
    assert_equal [2, ""], [status.exitstatus, out], err
    [":receipt is not an actor, a place or a thing", "Do not guess and do not add it yourself"].each do
      assert_includes err, it
    end
  end

  def test_the_launcher_says_when_it_cannot_find_its_own_files
    lonely = File.join(@dir, "lonely", "bin", "vademecum")
    FileUtils.mkdir_p(File.dirname(lonely))
    FileUtils.cp(LAUNCHER, lonely)
    File.chmod(0o755, lonely)
    File.symlink(LAUNCHER, link = File.join(@dir, "vademecum"))
    cases = {
      lonely => ["a copy of the launcher alone", "run bin/vademecum from a whole copy of the vademecum repository"],
      link   => ["a link, and no readlink on the path", "put readlink on the path, or run bin/vademecum by its own path"]
    }
    cases.each do |command, (what, remedy)|
      out, err, status = launch("check", EXAMPLE, path: [stubs], command:)
      assert_equal [69, ""], [status.exitstatus, out], "#{what}: #{err}"
      assert_equal 1, err.lines.size, "#{what}: #{err}"
      ["#{CANNOT}: it cannot find its own files", "not a mistake in the spec: #{remedy}."].each do
        assert_includes err, it, what
      end
    end
  end

  # The launcher starts Ruby without RubyGems: json has to load there too.
  def test_the_launcher_prints_the_spec_as_json
    out, err, status = launch("data", EXAMPLE, path: [stubs])
    assert_equal [0, ""], [status.exitstatus, err]
    assert_includes called, NO_GEMS
    assert_equal "accounting", JSON.parse(out).dig("product", "name")
    assert out.end_with?("}\n"), "one newline at the end"
  end

  # The program: which spec, which names

  def test_without_dir_every_command_asks_the_spec_in_vademecum_here
    here = project
    drawings = [[], %w[scenario share], %w[states note], %w[map], %w[map board]]
    [%w[check], %w[gaps], %w[stats], %w[status], %w[data], %w[about note], %w[who publish], %w[may writer],
     %w[scenario share], *["draw", SKETCH].flat_map { |verb| drawings.map { [verb, *it] } }, %w[covered share], %w[covered],
     [CASES], [CASES, "share"], [CASES, "publish"], [PAGE], [PAGE, "share"]].each do |args|
      code, out, err = ask(*args, here:)
      assert_equal [0, ""], [code, err], args.join(" ")
      refute_empty out, args.join(" ")
      assert_equal [code, out, err], ask(*args, File.join(here, "vademecum"), here:), "#{args.join(" ")} DIR as today"
    end
  end

  def test_after_draw_scenario_states_and_map_name_the_kind_of_drawing
    here = project
    maps = ["draw", SKETCH].to_h { [it, ask(it, "map", here:)] }
    %w[map states scenario].each { FileUtils.cp_r(File.join(here, "vademecum"), File.join(here, it)) }
    maps.each do |command, map|
      assert_equal map, ask(command, "map", here:), "#{command}: a directory named map changes nothing"
      assert_equal ask(command, "vademecum", here:), ask(command, "./map", here:), "such a directory is given as ./map"
      %w[states scenario].each { assert_equal 64, ask(command, it, here:).first, "#{command} #{it} wants a name" }
    end
  end

  # A sketch is the same drawing as plain text: its arguments are read as those of draw.
  def test_the_arguments_of_a_sketch_are_read_as_those_of_draw
    here = project
    book = Vademecum.load(File.join(here, "vademecum"))
    [[%w[scenario share], [:scenario, :share]], [%w[states note], [:states, :note]], [%w[map board], [:map, :board]],
     [%w[map], [:map]], [%w[map ./vademecum], [:map]], [[], []]].each do |args, asked|
      assert_equal [0, "#{book.sketch(*asked).chomp}\n", ""], ask(SKETCH, *args, here:), args.join(" ")
    end
    refute_equal ask("draw", "map", here:), ask(SKETCH, "map", here:), "plain text, not Mermaid"
    code, out, err = ask(SKETCH, "map", "vademecum", here:)
    assert_equal [2, ""], [code, out]
    assert_includes err, "write it with a slash: vademecum #{SKETCH} map ./vademecum"
  end

  def test_in_covered_and_draw_map_a_slash_makes_the_last_argument_the_directory
    here = project
    spec = File.join(here, "vademecum")
    covered, board, map = ask("covered", "share", here:), ask("draw", "map", "board", here:), ask("draw", "map", here:)
    %w[share board].each { FileUtils.mkdir_p(File.join(here, it)) }   # what lies here plays no part
    assert_equal covered, ask("covered", "share", here:)
    assert_equal board, ask("draw", "map", "board", here:)
    ["./vademecum", "vademecum/", spec].each do |dir|
      assert_equal covered, ask("covered", "share", dir, here:), dir
      assert_equal map, ask("draw", "map", dir, here:), dir
    end
    assert_equal covered, ask("covered", "share", ".", here: spec), ". and .. are paths too"
    assert_equal board, ask("draw", "map", "board", "vademecum", here:), "where the count decides, it decides alone"
  end

  def test_a_bare_directory_name_in_covered_or_draw_map_explains_itself
    here = project
    code, out, err = ask("draw", "map", "vademecum", here:)
    assert_equal [2, ""], [code, out]
    assert_includes err, ":vademecum is not an area or a place"
    assert_includes err, %("vademecum" is read as a name here; to give the directory of that name, write it with ) +
                         "a slash: vademecum draw map ./vademecum"
    code, _, err = ask("covered", "share", "vademecum", here:)
    assert_equal 2, code
    assert_includes err, "write it with a slash: vademecum covered share ./vademecum"
    code, _, err = ask(CASES, "vademecum", here:)   # with one argument after cases, a name unless written as a path
    assert_equal 2, code
    assert_includes err, "write it with a slash: vademecum #{CASES} ./vademecum"
    assert_equal ask(CASES, here:), ask(CASES, "./vademecum", here:)
    refute_includes ask("covered", "share", "lost", here:)[2], "slash", "no file of that name here: nothing to explain"
    FileUtils.mv(File.join(here, "vademecum"), File.join(here, "notes"))   # a spec under another name, none in vademecum/
    code, _, err = ask("covered", "share", "notes", here:)
    assert_equal 1, code
    assert_includes err, "There is no vademecum/ here"
    assert_includes err, "write it with a slash: vademecum covered share ./notes"
  end

  def test_no_spec_in_this_directory
    code, out, err = ask("check", here: @dir)
    assert_equal [1, ""], [code, out]
    assert_equal 1, err.lines.size
    ["There is no vademecum/ here (no directory #{File.join(@dir, "vademecum")})",
     "Run vademecum from the root of the project, or give the directory of the spec as the last argument",
     "To start a spec, write vademecum/main.rb at the root of the project", "docs/starting.md"].each do
      assert_includes err, it
    end
  end

  def test_a_tilde_is_expanded_where_it_can_be
    home = ENV["HOME"]
    here = project
    ENV["HOME"] = @dir   # ~ is the home of whoever runs the tool, as the shell would have it in a quoted path
    code, out, err = ask("check", "~/project/vademecum", here: @dir)
    assert_equal 0, code, err
    assert_includes out, LOADS
    # ~ of nobody on this machine cannot be expanded: taken as written, not a trace
    code, _, err = ask("about", "~nosuchuserzz", here:)
    assert_equal 2, code, err
    assert_includes err, ":~nosuchuserzz is not a name in the spec"
    code, _, err = ask("check", "~nosuchuserzz", here:)
    assert_equal 1, code, err
    assert_includes err, "there are no spec files here"
  ensure
    ENV["HOME"] = home
  end

  def test_wrong_usage
    here = project
    [[], %w[check a b], %w[status a b], %w[data a b], %w[about], %w[who a b c], %w[draw scenario], %w[draw states a b c],
     %w[draw map a b c], [SKETCH, "scenario"], [SKETCH, "states", "a", "b", "c"], [SKETCH, "map", "a", "b", "c"],
     [CASES, "a", "b", "c"], [PAGE, "a", "b", "c"], %w[frobnicate]].each do |args|
      code, out, err = ask(*args, here:)
      assert_equal [64, ""], [code, out], args.join(" ")
      assert_includes err, "Usage: vademecum COMMAND [NAME…] [DIR]"
    end
    assert_includes ask(here:)[2], "\n  status [DIR]               what waits: the open questions, the scenarios in "
    commands = Vademecum::CommandLine::USAGE.lines(chomp: true).grep(/\A  \S/)
    assert_equal ["#{SKETCH} [DIR]", "#{SKETCH} KIND [NAME] [DIR]"],
                 commands.map { it[2, 26].rstrip }.grep(/\A#{SKETCH} /)
    assert_equal ["#{CASES} [NAME] [DIR]"], commands.map { it[2, 26].rstrip }.grep(/\A#{CASES} /)
    assert_equal ["#{PAGE} [NAME] [DIR]"], commands.map { it[2, 26].rstrip }.grep(/\A#{PAGE} /)
    assert_includes Vademecum::CommandLine::USAGE, "In covered, in\n#{CASES} and #{PAGE} with one argument, and in draw"
    assert_includes Vademecum::CommandLine::USAGE, "#{Vademecum::CommandLine::UNWRITTEN} the page could not be written"
    code, out, err = ask(CASES, "share", "./vademecum", here:)
    assert_equal [0, ""], [code, err]
    assert_includes out, "Permission cases of :share — scenario"
    commands.each { assert_match(/\A  \S.{25} \S/, it, "every answer in the help starts in the same column") }
  end

  # The page: the one command that writes a file, and never into the project

  def test_the_page_is_written_into_the_cache_and_the_answer_says_where
    here = project
    code, out, err = ask(PAGE, here:)
    assert_equal [0, ""], [code, err]
    file = Dir[File.join(@dir, "cache", "vademecum", "*", "index.html")].first.to_s
    assert_match(%r{/cache/vademecum/notes-\h{8}/index\.html\z}, file)
    assert_equal ["Written: #{file}", "Open it in a browser: file://#{file}"], out.lines(chomp: true)
    assert_equal Vademecum.load(File.join(here, "vademecum")).page(written: "2026-12-18 11:40"), text(file)
    modes = [file, File.dirname(file), File.dirname(file, 2)].map { File.stat(it).mode & 0o777 }
    assert_equal [0o600, 0o700, 0o700], modes, "the page and the directories above it are the user's alone"
    assert_equal ["index.html"], Dir.children(File.dirname(file)), "nothing left beside it"
    assert_empty Dir.children(here) - ["vademecum"], "nothing written into the project"

    assert_equal [0, out, ""], ask(PAGE, "share", here:), "every page of a spec is written into the same file"
    assert_includes text(file), "<title>notes: share</title>"
    other = File.join(@dir, "other").tap { FileUtils.cp_r(here, it) }   # a spec of the same name elsewhere
    refute_equal out, ask(PAGE, here: other)[1], "two specs of one name: two pages"

    FileUtils.rm_r(File.join(@dir, "cache"))
    code, out, = ask(PAGE, here:, env: scratch.except("XDG_CACHE_HOME"))
    assert_equal 0, code
    assert_match(%r{\AWritten: #{Regexp.escape(File.join(@dir, "home", ".cache", "vademecum"))}/notes-\h{8}/}, out)
  end

  def test_a_cache_that_cannot_be_written_leaves_the_page_in_the_temporary_directory
    skip "as root every directory can be written" if Process.uid.zero?
    here = project
    FileUtils.mkdir_p(File.join(@dir, "cache"), mode: 0o500)
    code, out, err = ask(PAGE, here:)
    assert_equal [0, ""], [code, err]
    held = File.join(@dir, "tmp", "vademecum-#{Process.uid}")
    first, written, = out.lines(chomp: true)
    cache = Regexp.escape(File.join(@dir, "cache", "vademecum"))
    assert_match(/\AThe cache directory did not take the page \(#{cache}/, first)
    assert_match(/: Permission denied\); it is in the temporary directory\.\z/, first)
    assert_match(%r{\AWritten: #{Regexp.escape(held)}/notes-\h{8}/index\.html\z}, written)
    assert_equal 0o700, File.stat(held).mode & 0o777

    FileUtils.rm_r(held)
    File.chmod(0o500, File.join(@dir, "tmp"))
    code, out, err = ask(PAGE, here:)
    assert_equal [73, ""], [code, out]
    ["vademecum cannot write the page", "not a mistake in the spec", File.join(@dir, "cache", "vademecum"),
     File.join(@dir, "tmp", "vademecum-#{Process.uid}"), "Permission denied", "XDG_CACHE_HOME or TMPDIR"].each do
      assert_includes err, it
    end
    assert_empty Dir[File.join(@dir, "{cache,tmp}", "**", "*")], "nothing written"
  ensure
    %w[cache tmp].each { FileUtils.chmod(0o700, File.join(@dir, it)) if File.directory?(File.join(@dir, it)) }
  end

  # A link or a directory somebody else could change, where vademecum's own directory goes, is not written through.
  def test_a_planted_link_or_an_open_directory_is_not_written_into
    skip "as root every directory can be written" if Process.uid.zero?
    here, away = project, File.join(@dir, "away")
    FileUtils.mkdir_p([away, File.join(@dir, "cache"), File.join(@dir, "tmp")])
    File.symlink(away, File.join(@dir, "cache", "vademecum"))
    code, out, = ask(PAGE, here:)
    assert_equal 0, code
    assert_includes out, ": #{File.join(@dir, "cache", "vademecum")} is a symbolic link); it is in the temporary"
    assert_includes out, "Written: #{File.join(@dir, "tmp", "vademecum-#{Process.uid}")}/"

    FileUtils.rm_r(File.join(@dir, "tmp", "vademecum-#{Process.uid}"))
    File.symlink(away, File.join(@dir, "tmp", "vademecum-#{Process.uid}"))
    code, out, err = ask(PAGE, here:)
    assert_equal [73, ""], [code, out]
    assert_includes err, "#{File.join(@dir, "tmp", "vademecum-#{Process.uid}")} is a symbolic link"
    assert_empty Dir.children(away), "nothing written through a link"

    File.delete(File.join(@dir, "tmp", "vademecum-#{Process.uid}"))
    Dir.mkdir(File.join(@dir, "tmp", "vademecum-#{Process.uid}"), 0o700)
    File.chmod(0o777, File.join(@dir, "tmp", "vademecum-#{Process.uid}"))
    code, _, err = ask(PAGE, here:)
    assert_equal 73, code
    assert_includes err, "vademecum-#{Process.uid} is open to others (mode 0777)"
    assert_empty Dir.children(File.join(@dir, "tmp", "vademecum-#{Process.uid}"))
  end

  # The file the page is first written under is the program's own: one planted there is neither written through nor
  # taken away, and the program's own is not left behind when the page cannot take its name.
  def test_the_file_the_page_goes_in_under_is_new
    here, away = project, File.join(@dir, "away")
    assert_equal 0, ask(PAGE, here:).first
    leaf = File.dirname(Dir[File.join(@dir, "cache", "vademecum", "*", "index.html")].first)
    FileUtils.mkdir_p(away)
    File.write(File.join(away, "kept"), "kept")
    File.symlink(File.join(away, "kept"), File.join(leaf, ".index.html.#{Process.pid}"))
    code, out, = ask(PAGE, here:)
    assert_equal 0, code
    assert_includes out, "File exists); it is in the temporary directory."
    assert_equal "kept", File.read(File.join(away, "kept")), "nothing written through what was planted"
    assert File.symlink?(File.join(leaf, ".index.html.#{Process.pid}")), "and what was planted stays"

    File.delete(File.join(leaf, ".index.html.#{Process.pid}"), File.join(leaf, "index.html"))
    Dir.mkdir(File.join(leaf, "index.html"))
    code, out, = ask(PAGE, here:)
    assert_equal 0, code
    assert_includes out, "Is a directory); it is in the temporary directory."
    assert_equal ["index.html"], Dir.children(leaf), "the file under the other name is taken away"
  end

  # The cache and the temporary directory are taken only as absolute paths: a relative one would put the page wherever
  # the program happens to run.
  def test_a_relative_place_is_not_taken
    places = ->(env) { Vademecum::CommandLine.places(env).map { it[1] } }
    assert_equal ["/home/x/.cache", "/tmp"],
                 places.({ "HOME" => "/home/x", "XDG_CACHE_HOME" => "cache", "TMPDIR" => "t" })
    assert_equal ["/c", "/t"], places.({ "HOME" => "/home/x", "XDG_CACHE_HOME" => "/c", "TMPDIR" => "/t" })
    assert_equal ["/tmp"], places.({ "HOME" => "home", "XDG_CACHE_HOME" => "" })
    assert_equal ["/tmp"], places.({})
  end

  def test_a_directory_of_another_user_is_not_taken
    skip "as root every directory is one's own" if Process.uid.zero?
    error = assert_raises(Vademecum::CommandLine::Refused) { Vademecum::CommandLine.mine("/") }
    assert_equal "/ is another user's", error.message
  end

  # A text of a spec cannot act on the terminal: an answer shows it as a drawing does, without the characters that turn
  # its order round and with a space for a control character, and one for a line break, a carriage return among them.
  # The data keeps every value as it was written, and an error shows such a character as it is written in Ruby.
  def test_no_text_of_a_spec_moves_the_cursor_or_turns_a_line_round
    acts = /[\u202a-\u202e\u2066-\u2069]|[[:cntrl:]&&[^\n]]/
    odd  = "\u202ey\\u2066\\e[2J\\a\\r\\u0085z"
    spec = File.join(@dir, "odd", "")
    Dir.mkdir(spec)
    File.write(File.join(spec, "main.rb"), <<~RUBY)
      product :shop, "a #{odd}"
      actor :clerk, "who #{odd}"
      external :bank, "a #{odd}"
      define :sale, "what #{odd}" do
        states :open, closed: "over #{odd}"
        flag :late, "late #{odd}"
      end
      action :sell, "to sell #{odd}", creates: :sale, by: :clerk, if: "it #{odd}" do
        never if: "never #{odd}", because: "so #{odd}"
        effect "then #{odd}", via: :bank
      end
      scenario :day, :clerk, "a day #{odd}" do
        step :clerk, :sell, "this #{odd}"
        step :clerk, "goes home #{odd}"
      end
      rule :vat, "tax #{odd}", source: "the act #{odd}"
      setting :credit, "credit #{odd}", default: "#{odd}", by: :clerk
      question "what #{odd}?", about: :sale, assumed: "yes #{odd}"
    RUBY
    names = ["shop", "sale", "bank", "open", "day", "vat", "credit", "clerk", "sell", "late", "no\u202e\e"]
    asked = %w[check status gaps stats draw sketch covered cases].map { [it] } +
            names.flat_map { |one| %w[about who may scenario cases covered].map { [it, one] } } +
            names.product(%w[draw sketch], %w[scenario states map]).map { |one, *kind| [*kind, one] }
    asked.each do |args|
      _, out, err = ask(*args, spec, here: @dir)
      refute_match acts, out, args.inspect
      refute_match acts, err, args.inspect
    end
    _, out, = ask("about", "sell", spec, here: @dir)
    assert_equal ":sell — action (main.rb:8)\n  to sell y [2J  z\n", out.lines.first(2).join
    assert_equal ":no\\u202E\\e is not a name in the spec.", ask("about", "no\u202e\e", spec, here: @dir)[2].lines(chomp: true).first
    assert_includes JSON.parse(ask("data", spec, here: @dir)[1])["actions"].map { it["text"] },
                    "to sell \u202ey\u2066\e[2J\a\r\u0085z"

    File.write(File.join(spec, "main.rb"), "product :shop, \"a shop\"\naction :x, \"x\", on: :\"a\u202eb\\ec\", by: :shop\n" \
                                           "rule :y, \"y\" do\n  formula -> { raise \"a\\r\\e[2J\" }\n  example gives: 1\nend\n")
    err = ask("check", spec, here: @dir)[2]
    refute_match acts, err
    assert_includes err, "a\\u202Eb\\ec"
  end

  # Whatever ends the writing early, an error or a signal, right after the file is made, once it is written or as it
  # takes its own name: the file under the other name goes, and the page that was there stays as it was. What ends it
  # is raised from a trace of Ruby's own calls, so no signal is sent.
  def test_a_page_cut_short_leaves_no_file_behind
    here = project
    assert_equal 0, ask(PAGE, here:).first
    page   = Dir[File.join(@dir, "cache", "vademecum", "*", "index.html")].first
    before = text(page)
    left   = -> { Dir.glob(File.join(@dir, "**", ".index.html.*"), File::FNM_DOTMATCH) }
    File.write(File.join(here, "vademecum", "main.rb"), "#{NOTES}question \"why?\"\n")
    { "made" => [:c_return, :initialize, File], "written" => [:c_return, :write, File],
      "renamed" => [:c_call, :rename, File.singleton_class] }.each do |what, (event, name, owner)|
      cut = lambda do |error|
        hit = 0
        trace = TracePoint.new(event) { (hit += 1; raise error) if it.method_id == name && owner === it.self }
        answer = trace.enable(target_thread: Thread.current) { ask(PAGE, here:) }
        [answer, hit]
      ensure
        assert_operator hit, :>, 0, "#{what}: the trace has to cut the writing"
      end
      (code, out, err), = cut.(Errno::ENOSPC)
      assert_equal [73, "", 2], [code, out, err.scan(": No space left on device\n").size], "#{what}: #{err}"
      assert err.start_with?("vademecum cannot write the page: no directory takes it. This is not a mistake"), err
      assert_equal [[], before], [left.(), text(page)], what
      [Interrupt, SignalException.new("TERM"), NoMemoryError].each do |error|
        if error == NoMemoryError then assert_equal 69, cut.(error).first.first, what
        else assert_raises(error.is_a?(Class) ? error : error.class) { cut.(error) }
        end
        assert_equal [[], before], [left.(), text(page)], "#{what}: #{error}"
      end
    end
    assert_equal 0, ask(PAGE, here:).first
    refute_equal before, text(page), "and the next one is written"
  end

  # An answer that cannot be printed is not a place that could not be written: the page is written once, and the
  # failure is the output's, as it is for every other command.
  def test_a_broken_output_writes_the_page_once
    broken = Object.new
    def broken.puts(*) = raise(Errno::EPIPE)
    err = StringIO.new
    assert_raises(Errno::EPIPE) do
      Vademecum::CommandLine.run([PAGE], here: project, out: broken, err:, env: scratch, now: NOW)
    end
    assert_equal "", err.string
    assert_equal 1, Dir[File.join(@dir, "**", "index.html")].size
    refute File.exist?(File.join(@dir, "tmp")), "not written a second time in the temporary directory"
  end

  # A disk that is full, or no output at all: one line says that the answer was not written and why, with a code of its
  # own, also when the answer is short enough to wait in a buffer until the end.
  def test_an_answer_that_cannot_be_written_says_so
    skip "this system has no /dev/full" unless File.exist?("/dev/full")
    env = { "HOME" => @dir, "XDG_CACHE_HOME" => File.join(@dir, "cache") }
    [%w[check], %w[data], %w[draw], %w[page]].each do |args|
      _, err, status = capture(env, "sh", "-c", 'exec "$0" "$@" > /dev/full', RbConfig.ruby, *UTF8, PROGRAM, *args, File.join(EXAMPLE, ""))
      assert_equal [74, "vademecum could not write its answer: No space left on device. This is not a mistake in the spec.\n"],
                   [status.exitstatus, err], args.inspect
    end
    _, err, status = capture("sh", "-c", 'exec "$0" "$@" > /dev/full', RbConfig.ruby, *UTF8, PROGRAM, "--version")
    assert_equal [74, 1], [status.exitstatus, err.lines.size], err
  end

  # A standard output that is closed (>&-) is no pipe that a reader has closed, though Ruby would put one in its place:
  # nobody reads the answer, and that is said. Also of one that is open for reading only.
  def test_a_closed_output_says_so
    said = "vademecum could not write its answer: "
    [%w[check], %w[data], %w[page], %w[--version]].each do |args|
      asked = [LAUNCHER, *args, *(EXAMPLE + "/" unless args == %w[--version])]
      env = { "PATH" => stubs, "XDG_CACHE_HOME" => File.join(@dir, "cache") }
      [">&-", "1</dev/null"].each do |closed|
        _, err, status = capture(env, "/bin/sh", "-c", "exec \"$0\" \"$@\" #{closed}", *asked)
        assert_equal [74, 1], [status.exitstatus, err.lines.size], "#{args} #{closed}: #{err}"
        assert err.start_with?(said) && err.end_with?(". This is not a mistake in the spec.\n"), err
      end
    end
    # What does not go to the output is as it was: a name the spec does not know, and no spec.
    _, err, status = capture({ "PATH" => stubs }, "/bin/sh", "-c", 'exec "$0" "$@" >&-', LAUNCHER, "about", "nope", EXAMPLE)
    assert_equal 2, status.exitstatus, err
    assert_includes err, ":nope is not a name in the spec"
  end

  def test_an_output_that_is_closed_in_the_program_says_so
    out, err = StringIO.new, StringIO.new
    out.close_write
    assert_equal 74, Vademecum::CommandLine.run(["check", EXAMPLE], out:, err:)
    assert_equal "vademecum could not write its answer: not opened for writing. This is not a mistake in the spec.\n", err.string
  end

  # Whoever reads only the start of an answer closes the pipe: that is no failure, and nothing is said.
  def test_a_closed_pipe_ends_quietly
    [%w[draw], %w[check], %w[--version]].each do |args|
      reader, writer = IO.pipe
      reader.close
      said = File.join(@dir, "err")
      status = Process.wait2(Process.spawn(RbConfig.ruby, *UTF8, PROGRAM, *args, *(EXAMPLE unless args == %w[--version]), out: writer, err: said)).last
      writer.close
      assert_equal "", File.read(said), args.inspect
      assert_equal Signal.list["PIPE"], status.termsig, "as cat and grep end: #{status.inspect}"
    end
  end

  # A signal ends the tool as it ends any program: by the signal itself, which a shell sees as such, without a word.
  # The spec sends it from where the tool then is: a statement that is read, a formula that is tried.
  def test_a_signal_ends_the_tool_as_it_ends_any_program
    spec = File.join(@dir, "stopped.rb")
    head = "product :shop, \"a shop\"\nactor :clerk, \"a clerk\"\ndefine :order, \"an order\"\n"
    { "INT" => 2, "TERM" => 15, "HUP" => 1 }.each do |name, number|
      stop = "(Process.kill(:#{name}, Process.pid); sleep 5; 1)"
      ["action :x, \"to x\", on: :order, by: #{stop}\n",
       "rule :x, \"x\" do\n  formula ->(a:) { #{stop} }\n  example a: 1, gives: 1\nend\n",
       "action :x, \"x\", on: :order, by: (raise SignalException, \"#{name}\")\n"].each do |statement|
        File.write(spec, head + statement)
        out, err, status = capture(RbConfig.ruby, *UTF8, PROGRAM, "check", spec)
        assert_equal ["", "", number], [out, err, status.termsig], statement
      end
      _, err, status = launch("check", spec, path: [stubs])
      assert_equal ["", number], [err, status.termsig], "through the launcher"

      # The Ruby of mise is a child of the launcher, which ends by the same signal; its shell may name the signal.
      home = File.join(@dir, "mise-ruby").tap { ruby_stub(File.join(it, "bin"), "mise") }
      mise_stub(home)
      _, err, status = launch("check", spec, path: [stubs])
      assert_equal number, status.termsig, "through the launcher and mise: #{status.inspect}"
      refute_match(/The spec|formula|stopped/, err)
      File.delete(File.join(stubs, "mise"))
    end
  end

  # Before a spec is loaded and after it, too: while the program starts, and while it answers.
  def test_a_signal_is_no_backtrace_wherever_it_comes
    before = File.join(@dir, "early.rb")
    { "starting" => [":class", "it.path.end_with?(\"command_line.rb\")"], "answering" => [":call", "it.method_id == :about"],
      "checking" => [":call", "it.method_id == :check!"] }.each do |what, (event, here)|
      File.write(before, "at = TracePoint.new(#{event}) { (at.disable; Process.kill(:INT, Process.pid); sleep 5) if #{here} }\n" \
                         "at.enable\n")
      out, err, status = capture(RbConfig.ruby, *UTF8, "-r", before, PROGRAM, "about", "invoice", EXAMPLE)
      assert_equal ["", "", 2], [out, err, status.termsig], what
    end
  end

  # Memory that has run out is the machine's, no mistake in the spec: one line says so, with the code of a vademecum
  # that cannot run here and, when it ran out in Ruby of the spec, the file and the line; no backtrace. It is raised
  # here, never used up. Ruby may raise it without a backtrace ([]): then the line is that of the formula, or of the
  # statement whose block was running, or else the file stands alone. One that is frozen, or whose backtrace says no
  # file, stays as it is, and the line says no place.
  def test_memory_that_ran_out_is_one_line
    spec = File.join(@dir, "small", "")
    FileUtils.mkdir_p(File.join(spec, "sales"))
    File.write(File.join(spec, "main.rb"), "product :shop, \"a shop\"\nactor :clerk, \"a clerk\"\n")
    out_of = ->(more = "") { "raise(NoMemoryError, \"failed to allocate memory\"#{more})" }
    rule   = lambda do |raised|
      "rule :vat, \"x\" do\n  formula ->(net:) {\n    #{raised}\n  }\n  example net: 1, gives: 1\nend\n"
    end
    block  = ->(raised) { "scenario :day, :clerk, \"x\" do\n  step :clerk, \"opens\"\n  #{raised}\nend\n" }
    frozen = 'raise(NoMemoryError.new("failed").freeze)'
    { rule.(frozen) => nil, block.(frozen) => nil, "question #{frozen}\n" => nil, rule.(out_of.(", [\"\"]")) => nil,
      rule.(out_of.()) => ":3", rule.(out_of.(", []")) => ":2",
      block.(out_of.()) => ":3", block.(out_of.(", []")) => ":1",
      "question #{out_of.()}\n" => ":1", "question #{out_of.(", []")}\n" => "" }.each do |statement, line|
      File.write(File.join(spec, "sales", "vat.rb"), statement)
      [%w[check], %w[about shop], %w[data]].each do |args|
        out, err, status = launch(*args, spec, path: [stubs])
        place = " at sales/vat.rb#{line}" if line
        assert_equal [69, "", "vademecum cannot run here: Ruby ran out of memory#{place}. This is not a mistake in " \
                              "the spec.\n"], [status.exitstatus, out, err], "#{args}: #{statement}"
      end
    end
    one = File.join(spec, "sales", "vat.rb")
    File.write(one, "product :shop, \"a shop\"\nquestion #{out_of.()}\n")
    assert_equal [69, "", "vademecum cannot run here: Ruby ran out of memory at vat.rb:2. This is not a mistake in " \
                          "the spec.\n"], ask("check", one, here: @dir), "a spec of one file"
  end

  # Nor is it a mistake where no Ruby of the spec runs: while the program starts, and while it checks and answers.
  def test_memory_that_ran_out_is_no_backtrace_wherever_it_comes
    before = File.join(@dir, "early.rb")
    { "starting" => [":class", "it.path.end_with?(\"command_line.rb\")"],
      "answering" => [":call", "it.method_id == :about"],
      "checking" => [":call", "it.method_id == :check!"] }.each do |what, (event, here)|
      File.write(before, "at = TracePoint.new(#{event}) { (at.disable; raise NoMemoryError) if #{here} }\nat.enable\n")
      out, err, status = capture(RbConfig.ruby, *UTF8, "-r", before, PROGRAM, "about", "invoice", EXAMPLE)
      assert_equal [69, "", "vademecum cannot run here: Ruby ran out of memory. This is not a mistake in the spec.\n"],
                   [status.exitstatus, out, err], what
    end
  end

  def test_what_is_not_written
    here = project
    assert_equal 0, ask(PAGE, here:).first
    file = Dir[File.join(@dir, "cache", "vademecum", "*", "index.html")].first
    before = text(file)
    File.write(File.join(here, "vademecum", "main.rb"), "#{NOTES}rul :x, \"a rule\"\n")
    code, out, err = ask(PAGE, here:)
    assert_equal [1, ""], [code, out]
    assert_includes err, "The spec does not load"
    assert_equal before, text(file), "the page there stays as it was"

    File.write(File.join(here, "vademecum", "main.rb"), NOTES)
    code, out, err = ask(PAGE, "nte", here:)
    assert_equal [2, ""], [code, out]
    assert_includes err, ":nte is not a name in the spec. Did you mean :note?"
    code, _, err = ask(PAGE, "vademecum", here:)
    assert_equal 2, code
    assert_includes err, "write it with a slash: vademecum #{PAGE} ./vademecum"
    assert_equal before, text(file)
    assert_equal [0, ask(PAGE, here:)[1], ""], ask(PAGE, "./vademecum", here:)
    assert_equal ask(PAGE, here:), ask(PAGE, "notes", here:), "the product's own name: the whole spec"
  end

  def test_the_address_is_one_link_whatever_the_path
    here = project
    cache = File.join(@dir, "a b#cż")
    code, out, = ask(PAGE, here:, env: scratch.merge("XDG_CACHE_HOME" => cache))
    assert_equal 0, code
    written, address = out.lines(chomp: true)
    assert_equal "Written: #{cache}/vademecum/", written[/\AWritten: .*?vademecum\//]
    encoded = "#{@dir.b.gsub(%r{[^A-Za-z0-9/._~-]}) { format("%%%02X", it.ord) }}/a%20b%23c%C5%BC/vademecum/"
    assert address.start_with?("Open it in a browser: file://#{encoded}notes-"), address
  end

  # Every other command answers and writes nothing, here or anywhere.
  def test_no_other_command_writes_a_file
    here = project
    [%w[check], %w[gaps], %w[stats], %w[status], %w[data], %w[about note], %w[who publish], %w[may writer],
     %w[scenario share], %w[draw], [SKETCH], %w[covered], [CASES]].each do |args|
      assert_equal 0, ask(*args, here:).first, args.join(" ")
    end
    assert_empty %w[home cache tmp].select { File.exist?(File.join(@dir, it)) }
    assert_empty Dir.children(here) - ["vademecum"]
  end

  # The program as its own process

  def test_the_program_reads_the_spec_in_the_current_directory
    out, err, status = capture(RUBY, PROGRAM, "about", "note", chdir: project)
    assert_equal 0, status.exitstatus, err
    assert_includes out, ":note"
  end

  # As the launcher starts it, without RubyGems, and with them, as a Ruby started by hand has them: the hints alike,
  # and Ruby's own gem, which only RubyGems brings, is Ruby's all the same.
  def test_exit_codes_of_the_program
    here, bad, gem = project, File.join(@dir, "bad"), File.join(@dir, "gem")
    FileUtils.mkdir_p([bad, gem])
    File.write(File.join(bad, "main.rb"), %(product :notes, "a team's notes"\nrul :x, "a rule"\n))
    File.write(File.join(gem, "main.rb"), %(product :notes, "a team's notes"\ngem "rails"\n))
    { ["check", { chdir: @dir }] => [1, "There is no vademecum/ here"],
      ["check", bad, { chdir: here }] => [1, "main.rb:2: there is no word rul. Did you mean rule?"],
      ["check", gem, { chdir: here }] => [1, "main.rb:2: this is Ruby's gem, not a statement of a spec, and no file"],
      ["about", "nte", { chdir: here }] => [2, ":nte is not a name in the spec. Did you mean :note?"],
      ["about", { chdir: here }] => [64, "Usage:"] }.each do |(*args, options), (code, said)|
      [[NO_GEMS], []].each do |flags|
        _, err, status = capture(RUBY, *flags, PROGRAM, *args, **options)
        assert_equal code, status.exitstatus, "#{[*flags, *args].join(" ")}: #{err}"
        assert_includes err, said, flags.join
      end
    end
  end

  # Under the C locale, usual in containers and CI, a formula is quoted from its file as Ruby read it, in UTF-8.
  def test_under_the_c_locale_a_formula_that_is_not_ascii_is_quoted_as_it_stands
    spec = File.join(@dir, "shop").tap { FileUtils.mkdir_p(it) }
    File.write(File.join(spec, "main.rb"), <<~RUBY)
      product :shop, "a shop"
      rule :total, "what a basket costs" do
        formula ->(net:, tax:) { net + tax }   # net — before tax
        example net: 1, tax: 2, gives: 3
      end
    RUBY
    env = { "LC_ALL" => "C", "LANG" => nil, "LC_CTYPE" => nil, "LANGUAGE" => nil }
    out, err, status = capture(env, RUBY, NO_GEMS, PROGRAM, "about", "total", spec)
    assert_equal [0, ""], [status.exitstatus, err]
    assert_includes out, "    formula ->(net:, tax:) { net + tax }   # net — before tax   (main.rb:3)\n"
  end

  # Started as the launcher starts it, without RubyGems, with a home of the test's own: what writes the page loads.
  def test_the_program_writes_the_page_without_rubygems
    env = { "HOME" => File.join(@dir, "home"), "XDG_CACHE_HOME" => File.join(@dir, "cache"),
            "TMPDIR" => File.join(@dir, "tmp") }
    out, err, status = capture(env, RUBY, NO_GEMS, PROGRAM, PAGE, "share", chdir: project)
    assert_equal 0, status.exitstatus, err
    file = out[/\AWritten: (.*)$/, 1].to_s
    assert file.start_with?(File.join(@dir, "cache", "vademecum", "notes-")), out
    assert_includes text(file), "<title>notes: share</title>"
  end

  def test_a_ruby_older_than_3_4_is_turned_away_before_anything_is_read
    old = 'at_exit { print $LOADED_FEATURES.grep(%r{/lib/vademecum}).join(" ") }; ' \
          'Object.send(:remove_const, :RUBY_VERSION); RUBY_VERSION = "3.3.0"; load ARGV.shift'
    out, err, status = capture(RUBY, "-W0", "-e", old, PROGRAM, "check", EXAMPLE)   # warnings off: still said
    assert_equal 69, status.exitstatus, err
    assert_empty out, "nothing of vademecum may be required before the version check"
    assert_operator err.lines.size, :<=, 2
    [NEEDS, "found Ruby 3.3.0 at #{RUBY}", *SETUP].each { assert_includes err, it }
  end

  # Ruby parses a whole file before it runs any of it, so all of cli.rb must parse on an old Ruby. Prism cannot be
  # asked for a Ruby older than 3.3, so the newer syntax this repository likes is looked for by name as well.
  def test_the_program_parses_on_old_rubies
    assert_empty Prism.parse_file(PROGRAM, version: "3.3.0").errors.map(&:message)
    newer = nodes(Prism.parse_file(PROGRAM).value).filter_map do |node|
      case node.type
      in :it_local_variable_read_node | :it_parameters_node | :numbered_parameters_node then "it or _1"
      in :case_match_node | :match_predicate_node | :match_required_node then "pattern matching"
      in :implicit_node then "a hash shorthand"
      in :forwarding_parameter_node | :forwarding_arguments_node then "..."
      in :def_node if node.equal_loc then "an endless method"
      in :call_node if node.safe_navigation? then "&."
      else nil
      end
    end
    assert_empty newer, "lib/vademecum/cli.rb must parse on old Rubies"
  end

  def test_a_ruby_without_prism_says_so_in_one_line
    fake = File.join(@dir, "no-prism")
    FileUtils.mkdir_p(fake)
    File.write(File.join(fake, "prism.rb"), %(raise LoadError, "cannot load such file -- prism"\n))
    [[NO_GEMS], []].each do |flags|   # as the launcher starts it, and with RubyGems
      out, err, status = capture(RUBY, *flags, "-I", fake, PROGRAM, "check", EXAMPLE)
      assert_equal [69, ""], [status.exitstatus, out], err
      assert_equal 1, err.lines.size, err
      ["#{CANNOT}: Ruby #{RUBY_VERSION} at #{RUBY} cannot load Prism", "Ruby 3.4 or newer",
       "not a mistake in the spec"].each { assert_includes err, it }
    end
  end

  # Where Prism is a gem that comes with Ruby (4.1), only RubyGems finds it: a stand-in that does not load without it.
  def test_a_prism_that_only_rubygems_finds_is_loaded
    fake = File.join(@dir, "prism-as-a-gem")
    FileUtils.mkdir_p(fake)
    File.write(File.join(fake, "prism.rb"), PRISM_AS_A_GEM)
    out, err, status = capture(RUBY, NO_GEMS, "-I", fake, PROGRAM, "check", EXAMPLE)
    assert_equal [0, ""], [status.exitstatus, err]
    assert_includes out, LOADS
  end

  # Once RubyGems is there, whatever is required next goes through it, and a newer gem of the same name wins over what
  # comes with Ruby. So what the tool uses is loaded before it: these gems, installed for the user, stop the program,
  # and after Prism nothing more is loaded but the tool's own files and Prism's.
  def test_no_installed_gem_but_prism_stands_in_after_rubygems_is_loaded
    gems = File.join(@dir, "gems")
    env  = scratch.merge("GEM_HOME" => gems)
    %w[json did_you_mean find digest].each do |gem|
      lib = File.join(gems, "gems", "#{gem}-99.0", "lib")
      FileUtils.mkdir_p([lib, File.join(gems, "specifications")])
      File.write(File.join(lib, "#{gem}.rb"), %(abort "the gem #{gem} was loaded"\n))
      File.write(File.join(gems, "specifications", "#{gem}-99.0.gemspec"), <<~RUBY)
        Gem::Specification.new do |s|
          s.name, s.version, s.summary, s.authors = "#{gem}", "99.0", "a stand-in", ["nobody"]
          s.files, s.require_paths = ["lib/#{gem}.rb"], ["lib"]
        end
      RUBY
      _, err, = capture(env, RUBY, NO_GEMS, "-e", %(require "rubygems"; require "#{gem}"))
      assert_equal "the gem #{gem} was loaded\n", err, "RubyGems prefers the stand-in"
    end
    fake = File.join(@dir, "prism-as-a-gem")
    FileUtils.mkdir_p(fake)
    File.write(File.join(fake, "prism.rb"), <<~RUBY)
      #{PRISM_AS_A_GEM}
      loaded = $LOADED_FEATURES.dup
      at_exit { ($LOADED_FEATURES - loaded).grep_v(%r{/prism|/lib/vademecum}).each { |late| warn "late: \#{late}" } }
    RUBY
    { %w[data] => 0, %w[page] => 0, %w[about nte] => 2 }.each do |args, code|
      _, err, status = capture(env, RUBY, NO_GEMS, *UTF8, "-I", fake, PROGRAM, *args, chdir: project)
      assert_equal code, status.exitstatus, "#{args}: #{err}"
      refute_match(/was loaded|^late: /, err, args.first)
    end
  end

  # The list of what is loaded before RubyGems keeps up with what the files of the tool require.
  def test_whatever_the_tool_requires_is_loaded_before_rubygems
    required = Dir[File.join(ROOT, "lib", "**", "*.rb")].flat_map do |file|
      nodes(Prism.parse_file(file).value).grep(Prism::CallNode).select { it.name == :require }
        .map { it.arguments.arguments.first }.grep(Prism::StringNode).map(&:unescaped)
    end
    assert_includes required, "json"
    assert_empty required.uniq - Vademecum::OWN - %w[prism rubygems],
                 "required in lib/ and missing in Vademecum::OWN"
  end

  # Where Prism loads without RubyGems (3.4 and 4.0), the start does not wait for it: a RubyGems that stops the program.
  def test_rubygems_is_not_loaded_where_prism_loads_without_it
    fake = File.join(@dir, "no-rubygems")
    FileUtils.mkdir_p(fake)
    File.write(File.join(fake, "rubygems.rb"), %(abort "RubyGems was loaded"\n))
    prism = $LOAD_PATH.grep(/prism/).flat_map { ["-I", it] }   # where RubyGems found it for this test, if it did
    out, err, status = capture(RUBY, NO_GEMS, "-I", fake, *prism, PROGRAM, "check", EXAMPLE)
    assert_equal [0, ""], [status.exitstatus, err]
    assert_includes out, LOADS
  end

  # A Ruby that cannot load the spelling checker, started as the launcher starts it: no hint, and nothing else changes.
  # Before any file runs, while one runs, once all are in, and for a name the spec does not know.
  def test_a_ruby_without_did_you_mean_gives_no_hint
    fake, bad = File.join(@dir, "no-did-you-mean"), File.join(@dir, "bad")
    FileUtils.mkdir_p([fake, bad])
    File.write(File.join(fake, "did_you_mean.rb"), %(raise LoadError, "cannot load such file -- did_you_mean"\n))
    mistakes = { "rul :x, \"a rule\"" => "there is no word rul.\n",
                 "action :x, \"to x\", reads: :note, who: :writer" => "action does not take who:. It takes: ",
                 "action :x, \"to x\", reads: :note, by: :writr" => ":writr is not an actor or a role.\n" }
    mistakes.each do |line, said|
      File.write(File.join(bad, "main.rb"), "#{NOTES}#{line}\n")
      out, err, status = capture(RUBY, NO_GEMS, "-I", fake, PROGRAM, "check", bad)
      assert_equal [1, "", "The spec does not load:\n"], [status.exitstatus, out, err.lines.first], err
      assert_includes err, "main.rb:#{NOTES.lines.size + 1}: #{said}"
      assert_equal 2, err.lines.size, err
    end
    _, err, status = capture(RUBY, NO_GEMS, "-I", fake, PROGRAM, "about", "nte", chdir: project)
    assert_equal [2, ":nte is not a name in the spec.\n"], [status.exitstatus, err.lines.first], err
  end

  private
    # A project with its spec in vademecum/.
    def project
      File.join(@dir, "project").tap do |here|
        FileUtils.mkdir_p(File.join(here, "vademecum"))
        File.write(File.join(here, "vademecum", "main.rb"), NOTES)
      end
    end

    # The program in this process, as if started in the directory here: [exit code, out, err]. Its home, cache and
    # temporary directory are the test's own.
    def ask(*args, here:, env: scratch)
      out, err = StringIO.new, StringIO.new
      [Vademecum::CommandLine.run(args, here:, out:, err:, env:, now: NOW), out.string, err.string]
    end

    def scratch = { "HOME" => File.join(@dir, "home"), "XDG_CACHE_HOME" => File.join(@dir, "cache"),
                    "TMPDIR" => File.join(@dir, "tmp") }

    def nodes(node) = [node, *node.compact_child_nodes.flat_map { nodes(it) }]

    def stubs = File.join(@dir, "stubs").tap { ruby_stub(it, "path") }
    def log   = File.join(@dir, "log")
    def called = File.readlines(log, chomp: true)
    def starts = File.readlines(File.join(@dir, "starts"), chomp: true)   # every start of a stub ruby, in order
    def exported(who) = File.read(File.join(@dir, "env-#{who}"))   # what the launcher handed on, as export -p lists it
    def text(path) = File.read(path, encoding: Encoding::UTF_8)   # a page, read as UTF-8, as vademecum writes it

    # An executable shell script.
    def stub(dir, name, body)
      FileUtils.mkdir_p(dir)
      File.write(File.join(dir, name), "#!/bin/sh\n#{body}\n")
      File.chmod(0o755, File.join(dir, name))
    end

    # A ruby that writes which one it is, its arguments and its environment, and hands over to the Ruby of this test.
    def ruby_stub(dir, label)
      stub(dir, "ruby", <<~SH)
        printf '%s\\n' #{label} "$@" > "#{log}"
        echo #{label} >> "#{@dir}/starts"
        export -p > "#{@dir}/env-ruby-#{label}"
        exec "#{RUBY}" "$@"
      SH
    end

    # A mise that knows a Ruby 4.0 at home, or none; it writes where it was asked from, what, and its environment.
    def mise_stub(home)
      stub(File.join(@dir, "stubs"), "mise", <<~SH)
        { pwd; printf '%s\\n' "$*"; } > "#{@dir}/mise-asked"
        export -p > "#{@dir}/env-mise"
        #{home ? %([ "$*" = "where ruby@4.0" ] && { printf '%s\\n' "#{home}"; exit 0; }) : ""}
        echo "mise ERROR ruby@4.0 is not installed" >&2
        exit 1
      SH
    end

    # The one outside command the launcher uses, and only to follow a symbolic link.
    def tools
      File.join(@dir, "tools").tap do |dir|
        FileUtils.mkdir_p(dir)
        found = ENV.fetch("PATH").split(File::PATH_SEPARATOR).map { File.join(it, "readlink") }
        File.symlink(found.find { File.executable?(it) }, File.join(dir, "readlink"))
      end
    end

    # bin/vademecum, or a command found on the path, with nothing on the path but the given directories.
    def launch(*args, path:, command: LAUNCHER, env: {}, chdir: @dir)
      env = ENV.to_h.slice("HOME", "LANG", "LC_ALL", "TMPDIR").merge(env, "PATH" => path.join(File::PATH_SEPARATOR))
      capture(env, command, *args, unsetenv_others: true, chdir:)
    end

    # A child process: [out, err, status], out and err taken as UTF-8, as vademecum writes them, whatever the locale.
    def capture(*command, **options)
      out, err, status = Open3.capture3(*command, **options)
      [out.force_encoding(Encoding::UTF_8), err.force_encoding(Encoding::UTF_8), status]
    end
end
