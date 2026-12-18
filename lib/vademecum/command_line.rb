# frozen_string_literal: true

require_relative "../vademecum"

module Vademecum
  # The command line: which command, which names, which spec; the answer goes to out, a refusal to err, and the exit
  # code is returned. cli.rb runs it; requiring this file runs nothing.
  module CommandLine
    SKETCH = "sketch"   # the command that prints the drawings as plain text; its name is in this one place
    CASES  = "cases"    # the command that lists the permission cases; its name is in this one place

    USAGE = <<~TEXT
      Usage: vademecum COMMAND [NAME…] [DIR]
      DIR is the directory of the spec, or one file; without it, vademecum/ in the current directory. In covered, in
      #{CASES} with one argument, and in draw map or #{SKETCH} map with one argument after map, the last argument is DIR
      only when it is written as a path (with a /, as in ./spec, or . or ..); otherwise it is a name. After draw and
      #{SKETCH}, scenario, states and map name the kind of drawing.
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
        draw [DIR]                 every diagram of the spec as one Markdown document (Mermaid)
        draw scenario NAME [DIR]   one diagram: a scenario or a journey
        draw states NAME [DIR]     one diagram: the states of an entity and what changes them
        draw map [NAME] [DIR]      one diagram: what lives where in the product, an area or a place
        #{"#{SKETCH} [DIR]".ljust(26)} every drawing as plain text for a terminal, one after another
        #{"#{SKETCH} KIND [NAME] [DIR]".ljust(26)} one of them, as after draw: scenario NAME, states NAME, map [NAME]
      Exit codes: 0 answered (also "not stated"), 1 the spec does not load, 2 the spec does not know a name,
      64 wrong usage, 69 vademecum cannot run here (the message says why).
    TEXT

    SPEC = "vademecum"   # the directory of the spec at the root of the project it describes

    def self.run(args, here: Dir.pwd, out: $stdout, err: $stderr)
      command, names, dir, bare = parse(args)
      unless command
        err.puts USAGE
        return 64
      end
      if dir.nil? && !File.directory?(File.join(here, SPEC))
        err.puts "There is no spec in this directory (no directory #{File.join(here, SPEC)}). Give the directory " \
                 "of the spec as the last argument: vademecum #{args.join(" ")} DIR. To start one here, write " \
                 "#{File.join(SPEC, MAIN)}; vademecum's docs/starting.md says how.", *slash(args, bare, here)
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
        out.puts(case command
                 when "check"    then book.summary
                 when "about"    then book.about(names.first)
                 when "who"      then book.who(names.first)
                 when "may"      then book.may(names.first)
                 when "scenario" then book.scenario(names.first)
                 when "gaps"     then book.gaps_report
                 when "status"   then book.status
                 when "covered"  then names.empty? ? book.covered_by(tests(dir, here)) : book.covered(*names)
                 when "stats"    then book.stats
                 when "draw"     then book.draw(*names)
                 when SKETCH     then book.sketch(*names)
                 when CASES      then book.cases(names.first)
                 end)
        0
      rescue Vademecum::Unknown => error
        known = book.names(*{ "covered" => %i[scenario], CASES => %i[scenario journey action] }
                                .fetch(command, %i[area place]))
        err.puts error.message, *(slash(args, bare, here) unless known.include?(bare&.delete_prefix(":")&.to_sym))
        2
      rescue Vademecum::Misuse => error
        err.puts error.message
        64
      end
    end

    # [command, names as symbols, DIR or nil, the last argument when only the want of a slash made it a name], or nil
    # when the arguments fit no command. Where their number decides, it decides alone. Where it cannot (covered, cases
    # with one argument, and draw map with one argument after map), the last argument is DIR only when it is written
    # as a path. The arguments of the plain-text sketch are read as those of draw.
    def self.parse(args)
      command, *rest = args
      verb  = command == SKETCH ? "draw" : command                           # a sketch is asked for as a drawing
      kind  = rest.first&.delete_prefix(":")&.to_sym                         # the kind of drawing, after draw
      path  = rest.last&.then { it.include?("/") || %w[. ..].include?(it) }  # the last argument is written as a path
      open  = verb == "covered" || (verb == CASES && rest.size == 1) ||      # the count cannot tell
              (verb == "draw" && kind == :map && rest.size == 2)
      split = ->(given) { given ? [rest[...-1], rest.last] : [rest, nil] }    # [names, DIR]
      names, dir =
        case [verb, rest.size]
        in ["check" | "gaps" | "status" | "stats", 0 | 1]        then split.(rest.size == 1)
        in ["about" | "who" | "may" | "scenario", 1 | 2]         then split.(rest.size == 2)
        in ["covered", _]                                        then split.(path)
        in [CASES, 0 | 1 | 2]                                    then split.(rest.size == 2 || (open && path))
        in ["draw", 0]                                           then split.(false)
        in ["draw", 1] unless Book::DRAWINGS.include?(kind)      then split.(true)   # draw DIR
        in ["draw", 2 | 3] if %i[scenario states].include?(kind) then split.(rest.size == 3)
        in ["draw", 1 | 2 | 3] if kind == :map                   then split.(rest.size == 3 || (open && path))
        else return nil
        end
      [command, names.map { it.delete_prefix(":").to_sym }, dir, (rest.last if open && !dir)]
    end

    # When a name that was read as a name only for want of a slash is also a file or directory here: how to give it as
    # the directory of the spec instead.
    def self.slash(args, bare, here)
      return [] unless bare && File.exist?(expand(bare, here))

      ["\"#{bare}\" is read as a name here; to give the directory of that name, write it with a slash: " \
       "vademecum #{[*args[...-1], "./#{bare}"].join(" ")}"]
    end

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
