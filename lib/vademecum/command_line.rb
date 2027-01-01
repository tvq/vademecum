# frozen_string_literal: true

require "digest"
require_relative "../vademecum"

module Vademecum
  # The command line: which command, which names, which spec; the answer goes to out, a refusal to err, and the exit
  # code is returned. cli.rb runs it; requiring this file runs nothing.
  module CommandLine
    SKETCH = "sketch"   # the command that prints the drawings as plain text; its name is in this one place
    CASES  = "cases"    # the command that lists the permission cases; its name is in this one place
    PAGE   = "page"     # the command that writes the spec as one HTML page; its name is in this one place
    UNWRITTEN = 73      # the exit code of a page that no directory could take (EX_CANTCREAT): not the spec's fault
    UNSAID    = 74      # the exit code of an answer that could not be written to the output (EX_IOERR): a full disk
    Unsaid    = Class.new(StandardError)   # why an answer could not be written
    WRITTEN   = "%Y-%m-%d %H:%M"   # when a page was written, in local time, as the page says it
    Refused   = Class.new(StandardError)   # a directory the page is not written into, though the system allows it

    USAGE = <<~TEXT
      Usage: vademecum COMMAND [NAME…] [DIR]
      DIR is the directory of the spec, or one file; without it, vademecum/ in the current directory. In covered, in
      #{CASES} and #{PAGE} with one argument, and in draw map or #{SKETCH} map with one argument after map, the last
      argument is DIR only when it is written as a path (with a /, as in ./spec, or . or ..); otherwise it is a name.
      After draw and #{SKETCH}, scenario, states and map name the kind of drawing.
        check [DIR]                whether it loads and is consistent; how many gaps; what waits, in numbers
        about NAME [DIR]           all about a name: definition; who creates, reads, changes, deletes; rules, limits, questions
        who ACTION [DIR]           who may and under what condition, also the gate of the place
        may WHO [DIR]              what this actor or this role may do
        scenario NAME [DIR]        story of a scenario or journey: steps with when, never, then; what stands along the way
        gaps [DIR]                 gaps, grouped by kind; questions about the same name stand next to them
        status [DIR]               what waits: the open questions, the scenarios in progress, the drafts
        covered [SCENARIO…] [DIR]  the scenarios and cases the test files here name; with scenarios given, their share
        #{"#{CASES} [NAME] [DIR]".ljust(26)} the permission cases to test, of the spec or a scenario, journey or action
        stats [DIR]                statements per word and file
        data [DIR]                 the whole spec as one JSON document, for other programs
        draw [DIR]                 every diagram of the spec as one Markdown document (Mermaid)
        draw scenario NAME [DIR]   one diagram: a scenario or a journey
        draw states NAME [DIR]     one diagram: the states of an entity and what changes them
        draw map [NAME] [DIR]      one diagram: what lives where in the product, an area or a place
        #{"#{SKETCH} [DIR]".ljust(26)} every drawing as plain text for a terminal, one after another
        #{"#{SKETCH} KIND [NAME] [DIR]".ljust(26)} one of them, as after draw: scenario NAME, states NAME, map [NAME]
        #{"#{PAGE} [NAME] [DIR]".ljust(26)} the spec, or one name, as one HTML page for a browser; prints where it is
        --version                  which version of vademecum this is
      Exit codes: 0 answered (also "not stated"), 1 the spec does not load, 2 the spec does not know a name,
      64 wrong usage, 69 vademecum cannot run here (the message says why), #{UNWRITTEN} the page could not be written,
      #{UNSAID} the answer could not be written to the output (a full disk; the message says why).
    TEXT

    SPEC = "vademecum"   # the directory of the spec at the root of the project it describes

    # env decides where a page goes and now when it says it was written; the tests hand in their own.
    def self.run(args, here: Dir.pwd, out: $stdout, err: $stderr, env: ENV, now: Time.now)
      answer(args, here, out, err, env, now)
    rescue Unsaid => error
      err.puts "vademecum could not write its answer: #{error.message}. This is not a mistake in the spec."
      UNSAID
    end

    # Writes an answer, all of it: what waits in a buffer would fail only when the program ends, and nobody would be
    # told. A pipe that its reader has closed (draw | head -1) is no failure: Ruby then ends the program without
    # a word, as other tools end.
    def self.tell(out, *lines)
      out.puts(*lines)
      out.flush
    rescue Errno::EPIPE
      raise
    rescue SystemCallError, IOError => error
      raise Unsaid, error.is_a?(IOError) ? error.message : SystemCallError.new(nil, error.errno).message
    end

    def self.answer(args, here, out, err, env, now)
      if args == ["--version"]   # asks no spec, so it answers anywhere
        tell(out, "vademecum #{VERSION}")
        return 0
      end
      command, names, dir, bare = parse(args)
      unless command
        err.puts USAGE
        return 64
      end
      if dir.nil? && !File.directory?(File.join(here, SPEC))
        err.puts "There is no #{SPEC}/ here (no directory #{File.join(here, SPEC)}). Run vademecum from the root of " \
                 "the project, or give the directory of the spec as the last argument: vademecum #{args.join(" ")} " \
                 "DIR. To start a spec, write #{File.join(SPEC, MAIN)} at the root of the project; vademecum's " \
                 "docs/starting.md says how.", *slash(args, bare, here)
        return 1
      end

      begin
        book = Vademecum.load(expand(dir || SPEC, here))
      rescue Vademecum::Error => error
        err.puts "The spec does not load:\n#{error.message}"
        return 1
      rescue Vademecum::Unavailable => error
        err.puts error.message
        return 69
      end

      begin
        return page(book, names.first, expand(dir || SPEC, here), env, now, out, err) if command == PAGE

        text =
          case command
          when "check"    then book.summary
          when "about"    then book.about(names.first)
          when "who"      then book.who(names.first)
          when "may"      then book.may(names.first)
          when "scenario" then book.scenario(names.first)
          when "gaps"     then book.gaps_report
          when "status"   then book.status
          when "covered"  then names.empty? ? book.covered_by(tests(dir, here)) : book.covered(*names)
          when "stats"    then book.stats
          when "data"     then book.data(tests(dir, here))
          when "draw"     then book.draw(*names)
          when SKETCH     then book.sketch(*names)
          when CASES      then book.cases(names.first)
          end
        tell(out, command == "data" ? text : shown(text))   # the data keeps every value as it was written
        0
      rescue Vademecum::Unknown => error
        known = book.names(*{ "covered" => %i[scenario], CASES => %i[scenario journey action], PAGE => NAMING }
                                .fetch(command, %i[area place]))
        err.puts error.message, *(slash(args, bare, here) unless known.include?(bare && asked(bare)))
        2
      rescue Vademecum::Misuse => error
        err.puts error.message
        64
      end
    # Memory that has run out is the machine's, wherever it came: said in one line, with the place in the spec where
    # Ruby of the spec was running.
    rescue NoMemoryError => error
      place = Vademecum.origin(error, expand(dir || SPEC, here))&.then { " at #{Vademecum.harmless(it)}" }
      err.puts "vademecum cannot run here: Ruby ran out of memory#{place}. This is not a mistake in the spec."
      69
    end

    # An answer for a terminal, on which no text of the spec may move the cursor or turn a line round. Its
    # sentences are on one line each already; a carriage return that is left, in a quoted line of a formula, stands for
    # a line break, and does not lead back over what the line says.
    def self.shown(answer) = Vademecum.legible(answer).gsub(/\r\n?/, "\n")

    # [command, names as symbols, DIR or nil, the last argument when only the want of a slash made it a name], or nil
    # when the arguments fit no command. Where their number decides, it decides alone. Where it cannot (covered, cases
    # and page with one argument, and draw map with one argument after map), the last argument is DIR only when it is
    # written as a path. The arguments of the plain-text sketch are read as those of draw.
    def self.parse(args)
      command, *rest = args
      verb  = command == SKETCH ? "draw" : command                           # a sketch is asked for as a drawing
      kind  = rest.first&.then { asked(it) }                                  # the kind of drawing, after draw
      path  = rest.last&.then { it.include?("/") || %w[. ..].include?(it) }  # the last argument is written as a path
      open  = verb == "covered" || ([CASES, PAGE].include?(verb) && rest.size == 1) ||   # the count cannot tell
              (verb == "draw" && kind == :map && rest.size == 2)
      split = ->(given) { given ? [rest[...-1], rest.last] : [rest, nil] }    # [names, DIR]
      names, dir =
        case [verb, rest.size]
        in ["check" | "gaps" | "status" | "stats" | "data", 0 | 1] then split.(rest.size == 1)
        in ["about" | "who" | "may" | "scenario", 1 | 2]           then split.(rest.size == 2)
        in ["covered", _]                                          then split.(path)
        in [CASES | PAGE, 0 | 1 | 2]                               then split.(rest.size == 2 || (open && path))
        in ["draw", 0]                                             then split.(false)
        in ["draw", 1] unless Book::DRAWINGS.include?(kind)        then split.(true)   # draw DIR
        in ["draw", 2 | 3] if %i[scenario states].include?(kind)   then split.(rest.size == 3)
        in ["draw", 1 | 2 | 3] if kind == :map                     then split.(rest.size == 3 || (open && path))
        else return nil
        end
      [command, names.map { asked(it) }, dir, (rest.last if open && !dir)]
    end

    # An argument as a name of a spec, with or without its colon. A byte that is no UTF-8 stands in no name, and Ruby
    # makes no symbol of one: it is replaced, and the spec does not know the name. A line break is a space, as in
    # the names of a loaded spec.
    def self.asked(given) = Vademecum.one_line(Plain.text(given.delete_prefix(":")).to_sym)

    # When a name that was read as a name only for want of a slash is also a file or directory here: how to give it as
    # the directory of the spec instead.
    def self.slash(args, bare, here)
      return [] unless bare && File.exist?(expand(bare, here))

      ["\"#{bare}\" is read as a name here; to give the directory of that name, write it with a slash: " \
       "vademecum #{[*args[...-1], "./#{bare}"].join(" ")}"]
    end

    # Writes the page into the first directory that takes it and prints where it is. The page is made first, so a name
    # the spec does not know leaves the page there as it was. The directory is the user's cache, else one of the user's
    # own in the temporary directory, never the project; it is the same for a spec every time, so a tab open on it
    # shows the new page once it is reloaded. Every command but this one writes nothing.
    def self.page(book, name, spec, env, now, out, err)
      html  = book.page(name, written: now.strftime(WRITTEN))
      leaf  = "#{book.lines(:product).first.name.to_s.gsub(/[^A-Za-z0-9_-]/, "_")[0, 40]}-" \
              "#{Digest::SHA256.hexdigest(File.realpath(spec))[0, 8]}"   # two specs of one name: two pages
      tried, taken = [], nil
      places(env).each do |what, base, own|
        taken = [what, put(html, base, own, leaf)]
        break
      rescue SystemCallError, Refused => error
        why = error.is_a?(Refused) ? error.message : SystemCallError.new(nil, error.errno).message
        tried << [what, File.join(base, own, leaf), why]
      end
      unless taken
        err.puts "vademecum cannot write the page: no directory takes it. This is not a mistake in the spec.",
                 *tried.map { |_, at, why| "  #{at}: #{why}" },
                 "Make one of them writable, or set XDG_CACHE_HOME or TMPDIR to a directory of your own, and ask again."
        return UNWRITTEN
      end

      what, file = taken   # printed once it is written, so that what printing does wrong writes nothing again
      moved = tried.map { |was, at, why| "The #{was} did not take the page (#{at}: #{why}); it is in the #{what}." }
      tell(out, *moved, "Written: #{file}", "Open it in a browser: #{address(file)}")
      0
    end

    # Where a page may go, in order: [what it is, the directory, the one below it that is vademecum's own].
    def self.places(env)
      home  = env["HOME"].to_s
      cache = env["XDG_CACHE_HOME"].to_s.then do
        File.absolute_path?(it) ? it : (File.join(home, ".cache") if File.absolute_path?(home))
      end
      temp  = env["TMPDIR"].to_s.then { File.absolute_path?(it) ? it : "/tmp" }
      [*([["cache directory", cache, "vademecum"]] if cache), ["temporary directory", temp, "vademecum-#{Process.uid}"]]
    end

    # The page as base/own/leaf/index.html. base is made when it is missing; own and leaf are made one at a time and
    # taken only as real directories of this user that nobody else may enter, so that nothing is written through a link
    # or where somebody else could change it. The page goes in under another name, then takes its own at once; whatever
    # ends this early, a signal too, takes the file under the other name away.
    def self.put(html, base, own, leaf)
      made(base)
      dir  = [own, leaf].reduce(base) { |above, name| File.join(above, name).tap { mine(it) } }
      temp = File.join(dir, ".index.html.#{Process.pid}")
      begin
        ours = true   # before it is opened: a signal may come between its making and the next line
        File.open(temp, File::WRONLY | File::CREAT | File::EXCL, 0o600) { it.write(html) }
      rescue Errno::EEXIST
        ours = false   # what was there already is not this one's to take away
        raise
      end
      File.rename(temp, File.join(dir, "index.html"))
      File.join(dir, "index.html")
    ensure
      File.delete(temp) if ours && File.exist?(temp)   # once it has its own name, nothing is left under the other
    end

    # The directory that vademecum's own stand in (the cache or the temporary one), made with what is missing above it.
    def self.made(path)
      return if File.directory?(path)

      made(File.dirname(path))
      Dir.mkdir(path, 0o700)
    rescue Errno::EEXIST
      raise unless File.directory?(path)
    end

    # A directory of vademecum's own, made when it is missing and refused unless only this user can reach into it.
    def self.mine(path)
      begin
        Dir.mkdir(path, 0o700)
      rescue Errno::EEXIST
        nil   # there already: looked at below just as a new one is
      end
      stat = File.lstat(path)
      why  = if stat.symlink? then "a symbolic link"
             elsif !stat.directory? then "not a directory"
             elsif stat.uid != Process.uid then "another user's"
             elsif (stat.mode & 0o077).nonzero? then format("open to others (mode %04o)", stat.mode & 0o7777)
             end
      raise Refused, "#{path} is #{why}" if why
    end

    # The file:// address of a path, every byte outside [A-Za-z0-9/._~-] percent-encoded, so that it is one link.
    def self.address(path) = "file://#{path.b.gsub(%r{[^A-Za-z0-9/._~-]}) { format("%%%02X", it.ord) }}"

    # The test files that covered reads: those under the current directory, and only when the spec stands directly in
    # it (no DIR, or a DIR whose parent is the current directory) and is not the current directory itself. Otherwise
    # none: the tool cannot tell which project's tests are the spec's. For a file of a directory that stands in the
    # current directory, that directory is the one to give, as a path.
    def self.tests(dir, here)
      spec, root = expand(dir || SPEC, here), File.realpath(here)
      return Tests.away(dir, :itself) if File.realpath(spec) == root

      holder = File.realpath(File.dirname(spec))
      return Tests.walk(here, spec) if holder == root
      return Tests.away(dir, :elsewhere) unless holder.start_with?(File.join(root, ""))
      return Tests.away(dir, :below) unless File.file?(spec) && File.dirname(holder) == root

      Tests.away(dir, :within, File.dirname(dir).then { it.include?("/") ? it : "./#{it}" })
    end

    # An argument as an absolute path. A quoted ~ or ~name is expanded as the shell would have done it; a ~name of
    # nobody on this machine cannot be, and is taken as written.
    def self.expand(given, here)
      File.expand_path(given, here)
    rescue ArgumentError
      File.absolute_path(given, here)
    end
  end
end
