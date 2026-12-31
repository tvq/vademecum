# frozen_string_literal: true

require "find"

module Vademecum
  # The names that the test files of a project carry, read as text: no test is run, no language is parsed, git is not
  # asked. A test file names a scenario with the marker scenario :NAME, and a permission case with its name whole. The
  # walk returns values (the name, the file below the root, the line); the Book makes the answer from them.
  module Tests
    # A file is a test file when a directory on its path below the root has one of these names, or its own name
    # matches one of these patterns (case-sensitively: *Test.* does not take latest.js).
    DIRECTORIES = %w[test tests spec specs e2e __tests__ cypress playwright].freeze
    FILES       = %w[*_test.* *.test.* test_*.* test.* tests.* *_spec.* *.spec.* *Test.* *Tests.* *.feature].freeze
    # Never entered, at any depth, besides a directory whose name starts with a dot. In a test directory a directory
    # of an everyday name holds the tests of a feature so called, so those of OUTSIDE are skipped only outside one.
    NEVER   = %w[node_modules __snapshots__ test-results site-packages __pycache__].freeze
    OUTSIDE = %w[vendor target dist build out coverage tmp log deps _build venv reports].freeze
    # A directory below the root is another project, and not entered, when it holds a REPOSITORY (a file or
    # a directory), or a directory SPEC (the spec's directory, as the command line names it) and is no test directory
    # and lies in none: test/vademecum/ holds a project's tests of its spec.
    REPOSITORY = ".git"
    SPEC       = "vademecum"
    # Not read: documents, reports and lock files; a file over LARGEST bytes; one with a zero byte in its first SNIFF.
    DOCUMENTS = %w[*.md *.txt *.html *.xml *.log *.map *.lock *-lock.json *-lock.yaml].freeze
    LARGEST   = 1_000_000
    SNIFF     = 8192

    # The two markers, made of the parts of a case's name (Book::Case), so that they change with them. A name is what
    # Case::SPELLED allows; the name of a case stands whole, ACTION.WHO[.SITUATION…].VERDICT, on one line: no letter,
    # digit, _ or dot right before it, and after it no letter, digit or _, nor a dot that goes on with a name.
    LETTER   = Book::Case::SPELLED.source[/\[(.+)\]/, 1]
    JOIN     = Regexp.escape(Book::Case::JOIN)
    VERDICT  = Book::Case::VERDICTS.values.map { Regexp.escape(it) }.join("|")
    SCENARIO = /(?<![#{LETTER}])scenario[ \t]+:([#{LETTER}]+)/
    CASE     = /(?<![#{LETTER}#{JOIN}])((?:[#{LETTER}]+#{JOIN}){2,}(?:#{VERDICT}))(?![#{LETTER}]|#{JOIN}[#{LETTER}])/

    # A name a test file carries, the file below the root and the line.
    Marker = Data.define(:name, :file, :line) do
      def at = "#{file}:#{line}"
    end
    # What a walk found: the files and directories it looked at, the test files it read, and the places below the
    # root of what it found and did not read, by why: :document in a test directory; :large, :binary (a zero byte),
    # :unreadable, :link (a link in a test directory or named like a test) and :project (another project) wherever
    # they stand. Then the markers of scenarios and the names of cases. alone: the spec is one file in the root, and
    # the files next to it were not read as tests. away is an Away when nothing was read, because of where the spec is.
    Found = Data.define(:looked, :read, :passed, :scenarios, :cases, :alone, :away)
    # The spec as given, and why its tests are not looked for: it is the current directory :itself; it lies outside
    # the current directory (:elsewhere) or deeper in it (:below); or it is a file of a directory that stands in the
    # current directory (:within), the directory to give instead.
    Away = Data.define(:given, :why, :instead)

    # Nothing was looked at: the spec alone is asked.
    def self.none
      Found.new(looked: 0, read: 0, passed: {}, scenarios: [], cases: [], alone: false, away: nil)
    end

    def self.away(given, why, instead = nil)
      given, instead = [given, instead].map { it&.b&.force_encoding(Encoding::UTF_8)&.scrub }
      none.with(away: Away.new(given:, why:, instead:))
    end

    # Every test file under root, in the order of Find, which sorts each directory; spec, the directory or file of the
    # spec, is passed over. A skipped directory is not entered; a link, a pipe or a device is not a file. Paths are
    # compared as bytes, and a place is the path below the root made valid UTF-8, whatever the locale.
    def self.walk(root, spec)
      root, spec = File.realpath(root).b, File.realpath(spec).b
      alone = File.file?(spec)
      looked, read, scenarios, cases = 0, 0, [], []
      passed = Hash.new { |all, why| all[why] = [] }
      Find.find(root) do |path|
        looked += 1
        next if path.b == root

        file   = path.b.delete_prefix("#{root}/".b).force_encoding(Encoding::UTF_8).scrub
        below  = file.split("/")
        name   = below.last
        inside = below[...-1].intersect?(DIRECTORIES)
        stat   = File.lstat(path)
        if stat.directory?
          shut = path.b == spec || skip?(name, inside)
          why  = if shut then nil
                 elsif other?(path, name, inside) then :project
                 elsif !(File.readable?(path) && File.executable?(path)) then :unreadable
                 end
          passed[why] << "#{file}/" if why
          Find.prune if shut || why
          next
        end
        passed[:link] << file if stat.symlink? && (inside || DIRECTORIES.include?(name) || test?(name))
        next unless stat.file? && path.b != spec && (inside || test?(name)) && !(alone && below.one?)

        why = if DOCUMENTS.any? { File.fnmatch?(it, name) } then :document
              elsif stat.size > LARGEST then :large
              elsif (text = File.binread(path)).byteslice(0, SNIFF).include?("\0") then :binary
              end
        if why
          passed[why] << file if inside || why != :document
          next
        end

        read += 1
        text.force_encoding(Encoding::UTF_8).scrub.each_line.with_index(1) do |row, line|
          scenarios.concat(row.scan(SCENARIO).map { Marker.new(name: it.first.to_sym, file:, line:) })
          cases.concat(row.scan(CASE).map { Marker.new(name: it.first, file:, line:) })
        end
      rescue SystemCallError   # a file or directory that cannot be read: skipped and said, never a trace
        passed[:unreadable] << file
      end
      Found.new(looked:, read:, passed: passed.to_h { |why, at| [why, at.freeze] }.freeze, scenarios: scenarios.freeze,
                cases: cases.freeze, alone:, away: nil)
    end

    # A directory that is not entered by its name.
    def self.skip?(name, inside) = name.start_with?(".") || NEVER.include?(name) || (!inside && OUTSIDE.include?(name))
    def self.test?(name) = FILES.any? { File.fnmatch?(it, name) }

    # A directory that holds another project.
    def self.other?(path, name, inside)
      File.exist?(File.join(path, REPOSITORY)) ||
        (!inside && !DIRECTORIES.include?(name) && File.directory?(File.join(path, SPEC)))
    end
  end
end
