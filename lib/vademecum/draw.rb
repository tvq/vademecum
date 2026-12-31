# frozen_string_literal: true

module Vademecum
  # Diagrams as text, derived from the spec and never drawn by hand. The text is Mermaid, which GitHub and GitLab
  # render inside Markdown: the pictures need no build step and are drawn again whenever the spec changes. What a
  # drawing shows is worked out once (scene_of, legs_of, life_of, chart_of, grid) and only then written as Mermaid;
  # sketch.rb writes the same as plain text. A name or a sentence of the spec goes into Mermaid only through ident (an
  # id), inert, spelled, unmarked or unbroken (a label), so that it stands in a picture as text and starts nothing
  # there; into the Markdown around the pictures only through sentence (a heading, a line, an item of a list,
  # a cell of a table), code (a name in a line) or cell (a name in a code span in a table), so that it stays where it
  # is put.
  class Book
    DRAWINGS = %i[scenario states map].freeze
    SHOWN    = 5   # effects listed under one step of a drawn scenario
    ROW      = 44  # characters in a row of a label, unless one word is longer
    SHORT    = 30  # the same in a scenario, whose width is that of its notes and arrows set side by side
    # The top of every scenario, one line of settings between the two that mark it: the participants closer together
    # and in smaller boxes than Mermaid sets them, so that a scenario fits a page, and a font. Without a font Mermaid
    # measures a note in the font of the page around it and draws the text in its own, wider than the box. The list is
    # Mermaid's own at version 11 without the semicolon at its end, which makes the whole of it void where Mermaid
    # measures. The settings are no directive (%%{init: ...}%%): Mermaid draws nothing on a page whose first drawing has
    # one, as it asks for the kind of that drawing before it knows any.
    SETTINGS = <<~TEXT.chomp.freeze
      ---
      config: {fontFamily: "trebuchet ms, verdana, arial, sans-serif", sequence: {actorMargin: 10, width: 100}}
      ---
    TEXT
    # The top of every journey: room for the second row of a scenario's title, which Mermaid 11 sets under the first
    # step without it (Mermaid 12 makes the room itself). A title has no more rows than these (titled).
    TITLED = <<~TEXT.chomp.freeze
      ---
      config: {flowchart: {subGraphTitleMargin: {top: 0, bottom: 24}}}
      ---
    TEXT
    TITLE_ROWS = 2
    # The characters that embed, override or isolate a direction of writing: what follows one stands in another order
    # than it was written ("pay", U+202E and "now" as "paywon"). The marks that a text written from right to left needs
    # (U+200E, U+200F, U+061C) are none of them.
    TURNS   = "\u202a-\u202e\u2066-\u2069"
    # The control characters: a line feed and a carriage return, which end a line of an answer on the page, are none.
    CONTROL = /[[:cntrl:]&&[^\n\r]]/
    # What Mermaid reads in a label as more than text, and how it is written: a hash, a semicolon or a quote ends the
    # label early; < and > are markup, a backtick a Markdown string; %% opens a directive, [[ a choice, a fork or
    # a join of states: each as its entity code, of a pair the first. $$ is math, fa:fa-NAME an icon and \n a line
    # break, which would start a row of its own, a forged mark, under a name; and Mermaid's own spelling of a code
    # while it reads (U+FB02 and a degree sign for &, a pilcrow and a sharp s for the semicolon) would come out as that
    # code. It looks for these after it has decoded its codes in a label that holds a line break, so there a code is no
    # help: a word joiner (U+2060, which shows as nothing) stands after the first $ of a pair, the colon of an icon, the
    # backslash, the U+FB02 and the pilcrow.
    MERMAID_CODES = { "#" => "#35;", ";" => "#59;", '"' => "#quot;", "<" => "#lt;", ">" => "#gt;", "`" => "#96;",
                      "%" => "#37;", "[" => "#91;", "$" => "$#8288;", ":" => ":#8288;", "\\" => "#92;#8288;",
                      "\ufb02" => "\ufb02#8288;", "\u00b6" => "\u00b6#8288;" }.freeze
    MERMAID_MARKS = /[#;"<>`]|%(?=%)|\$(?=\$)|\[(?=\[)|(?<=fa|fa[bklrs]):(?=fa-[A-Za-z0-9_-])|\\(?=n)|
                     \ufb02(?=\u00b0)|\u00b6(?=\u00df)/x
    # What Markdown reads in a sentence as more than text: some characters anywhere, others only at its start; and the
    # hashes at its end, which a heading would drop.
    # An address is among them (http://…, www.…, a mail address): as a link it would show the backslashes of the
    # characters in it, or lead to a part of the address only.
    MARKDOWN_MARKS = %r{[\\`*_\[\]<>&|~@]|:(?=//)|(?<=www)\.|\A[#+=-]|#(?=#*\z)|\A\d+\K[.)]}i
    PLAIN_WORD     = /\A[[:alnum:]]+(?:_+[[:alnum:]]+)*\z/   # a name Markdown reads as text, its underscores too
    # A line of a flowchart or a state diagram that holds direction, a space and a way (direction LR) is taken whole
    # as a statement of the direction, in any case and wherever it stands: one letter of the word is written as its
    # code. The spaces are those of JavaScript's \s.
    DIRECTED = /(?<=directio)n(?=[\s\u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]+(?:TB|BT|RL|LR|TD))/i
    # What is more than text in a label of a state diagram, and there alone. The marks of Markdown: a star, an
    # underscore that does not stand inside a word, and a backslash, which goes when a mark follows it. And a colon
    # before another colon or at the end, where the text of a move ends and the picture fails. In a scenario these are
    # text, and a code there would only make the box of a note wider.
    LIFE_MARKS = /[*\\]|(?<![[:alnum:]])_|_(?![[:alnum:]])|:(?=:|[[:space:]]*\z)/

    # wrap: and nowrap: at the start of a text of a scenario, which Mermaid takes for a setting and drops.
    WRAPPED = /\A[[:space:]\ufeff]*:?(?:no)?wrap\K:/
    # A reference to an entity (&lt;, also &lt), which is one character where Mermaid puts a label into the picture as
    # HTML: on a map, in a life and in a journey.
    REFERENCE = /&(?=[#A-Za-z])/
    # A line that Mermaid takes for a style: it takes the last semicolon away, which breaks the code before it, and in
    # a scenario the rest of the line goes with it. One letter of the word is written as its code, only in such a line.
    STYLED     = /(?:style|classDef).*:\S*#.*;/
    STYLE_WORD = /(?<=styl)e|(?<=classDe)f/

    # A scenario: the actors who take a step (the hero last, next to the system), the system, the outside services
    # it calls, and its steps.
    Scene = Data.define(:people, :system, :outside, :steps)
    # One step: who takes it; the action, nil for a step outside the system; what the arrow says, or the step's own
    # words; the outside service the action goes through; the calls to outside services, [service, the effect];
    # the first SHOWN of the other effects; the rest of them, in the same order. Every effect is in the words of the
    # story.
    Exchange = Data.define(:who, :action, :text, :via, :calls, :said, :rest) do
      def more = rest.size
    end
    # The life of an entity: its states, where it starts (the initial state first), the moves [from, to, label] with
    # from nil for any state, and the states nothing leads to.
    Life = Data.define(:states, :starts, :moves, :lost)
    # What exists: [area or nil, the entities it defines], and the ties [from, to, label, dotted].
    Chart = Data.define(:areas, :ties)

    # One diagram as bare Mermaid text; with no kind, every diagram of the spec as one Markdown document.
    def draw(kind = nil, name = nil)
      return album unless kind

      line = subject(kind, name)
      case kind
      when :scenario then line.word == :journey ? strip(line) : sequence(line)
      when :states   then life(line)
      when :map      then chart(line)
      end
    end

    # The life of an entity: its states, what it starts as, and the actions and events that move it. A move
    # from any state is drawn once, from a box that stands for all of them. None without states. Worked out once for
    # each entity.
    def life_of(entity)
      (@lives ||= {}.compare_by_identity)[entity] ||= begin
        states = values(entity.name, %i[state])
        return if states.empty?

        moves = moves_of(entity)
        edges = moves.flat_map do |move|
          doing = doing_of(move.line)
          label = "#{doing.name}#{" (event)" if doing.word == :event}"
          move.to.flat_map { |to| (move.from.empty? ? [nil] : move.from).map { [it, to, label] } }
        end
        first   = initial(inner(entity, :states).find { life?(it) })
        other   = (born(entity) & states) - [first]
        reached = [first, *other, *moves.flat_map(&:to)]
        Ractor.make_shareable(Life.new(states:, starts: [first, *other], moves: edges.uniq, lost: states - reached))
      end
    end

    private
      # What a drawing of a kind is of: a scenario or a journey; an entity; the product (nil), an area or a place.
      def subject(kind, name)
        case kind
        when :scenario then known!(name, names(:scenario, :journey), "a scenario or a journey")
        when :states   then known!(name, names(*ENTITY), "an actor, a place or a thing")
        when :map      then name && known!(name, names(:area, :place), "an area or a place")
        end
      end

      # A scenario: who asks the system for what, in order, and what follows each time. The hero stands next to the
      # system, the other actors to the left, outside services to the right: those that a step calls, and no other.
      def scene_of(scenario)
        steps   = inner(scenario, :step).map { exchange(it, scenario) }
        outside = steps.flat_map { |step| [step.via, *step.calls.map(&:first)] }.compact.uniq
        people  = [*(steps.map(&:who).uniq - [scenario.args[1]]).reverse, scenario.args[1]]
        Scene.new(people:, system: lines(:product).first.name, outside:, steps:)
      end

      # One step: the request, the calls to outside services, and what follows, each effect in the words of the story
      # (outcome): when, why and about what. A long list of effects is cut after SHOWN lines, those of the scenario's
      # own area first; the rest is kept for the text under the drawing (left_out).
      def exchange(step, scenario)
        who, action = step.args
        unless action.is_a?(Symbol)
          return Exchange.new(who:, action: nil, text: step.text, via: nil, calls: [], said: [], rest: [])
        end

        doing = intro(action)
        kind  = step.opts[:if] && " (#{Vademecum.list(step.opts[:if]).join(", ")})"
        told  = ->(effect) { outcome(effect, doing) }
        calls, said = follows(step).partition { it.opts[:via] }
        said  = said.sort_by.with_index { |effect, i| [effect.area == scenario.area && !effect.within ? 0 : 1, i] }
        Exchange.new(who:, action:, text: "#{action}#{kind}: #{doing.text}#{" — #{step.text}" if step.text}",
                     via: doing.opts[:via], calls: calls.map { [it.opts[:via], told.(it)] },
                     said: said.first(SHOWN).map(&told), rest: said.drop(SHOWN).map(&told))
      end

      # A journey: its scenarios in order, each with its steps as [who, what, action or nil outside the system].
      def legs_of(journey)
        Vademecum.list(journey.opts[:through]).map { intro(it) }.map do |part|
          [part, inner(part, :step).map do |step|
            who, action = step.args
            action.is_a?(Symbol) ? [who, intro(action).text, action] : [who, step.text, nil]
          end]
        end
      end

      def stateless(entity) = "not stated: :#{flat(entity.name)} has no states"

      # What lives where, whose it is and what it has: the whole product, one area or one place. An area is a box
      # around what it defines, wherever that lives. The things that these live in and whose they are are shown too,
      # with no tie to them; of places, only the one that the in: of a thing leads to (place_of), so a mark may
      # name a place that is not shown.
      def chart_of(scope)
        all   = lines(*ENTITY)
        homes = scope&.word == :area ? lines(:place).select { it.area == scope.name }.map(&:name) : [scope&.name]
        mine  = all.select { scope.nil? || it.area == scope.name || homes.include?(place_of(it.name)) }
        edges = mine.flat_map { ties(it) }
        named = [*mine.filter_map { it.opts[:in] }.reject { sort(it) == :place },
                 *mine.flat_map { Vademecum.list(it.opts[:of]) }, *edges.map { it[1] }]
        shown = all.select { mine.include?(it) || named.include?(it.name) }
        shown |= shown.filter_map { place_of(it.name) }.map { intro(it) }
        Chart.new(areas: shown.group_by(&:area).to_a, ties: edges.uniq)
      end

      # What stands under the name of an entity on the map: what it lives in (in:) and whose it is (of:), as written.
      def marks(line) = %i[in of].flat_map { |word| Vademecum.list(line.opts[word]).uniq.map { "#{word} #{it}" } }

      # The lines of an entity: what it has, and who belongs to it.
      def ties(line)
        has  = inner(line).select { %i[one many].include?(it.word) && target(it) }
          .map { [line.name, target(it), [it.word, *(it.name if it.text)].join(" "), false] }
        open = inner(line, :accessed_by).reject { it.opts[:through] }
          .flat_map { |door| door.args.map { [it, line.name, "belongs", true] } }
        [*has, *open].select { |_, to, *| intro(to) }
      end

      # Who may do what: one column per actor or role, one row per action, [action, cells] with a cell "yes", "if" or
      # empty. The conditions are in `who ACTION`.
      def grid
        columns = acting
        rows = lines(:action).map do |doing|
          [doing, columns.map do |who|
            mine = permits_for(doing, who)
            mine.empty? ? "" : (mine.any?(&:bare?) ? "yes" : "if")
          end]
        end
        [columns, rows]
      end

      # The entities that have states, in the order of the spec.
      def living = @living ||= lines(*ENTITY).select { |line| values(line.name, %i[state]).any? }.freeze

      def sequence(scenario)
        scene  = scene_of(scenario)
        system = scene.system
        [SETTINGS, "sequenceDiagram", *scene.people.map { "  actor p_#{ident(it)} as #{inert(it)}" },
         "  participant p_#{ident(system)} as #{inert(system)}",
         *scene.outside.map { "  participant p_#{ident(it)} as #{inert(it)}" },
         *scene.steps.flat_map { arrows(it, system) }].then { picture(it) }
      end

      # One step: the request, the calls to outside services, and one note with what follows.
      def arrows(step, system)
        return ["  Note over p_#{ident(step.who)}: #{rows(inert(step.text), SHORT)}"] unless step.action

        note = [*step.said.map { "• #{it}" }, *("… and #{step.more} more: about #{step.action}" if step.more > 0)]
          .map { rows(inert(it), SHORT) }
        ["  p_#{ident(step.who)}->>p_#{ident(system)}: #{rows(inert(step.text), SHORT)}",
         *("  p_#{ident(system)}->>p_#{ident(step.via)}: #{rows(inert(step.via), SHORT)}" if step.via),
         *step.calls.map { |to, text| "  p_#{ident(system)}->>p_#{ident(to)}: #{rows(inert(text), SHORT)}" },
         *("  Note right of p_#{ident(system)}: #{note.join("<br/>")}" unless note.empty?)]
      end

      # A journey: its scenarios in order, one under another, each with its steps. Side by side they are wider than
      # a page can show. A scenario the journey comes back to has the number of the leg in its ids (g3_NAME), since
      # Mermaid draws one box for one id.
      def strip(journey)
        legs  = legs_of(journey)
        names = legs.map { |part, _| part.name }
        ids   = names.each_with_index.map { |name, i| "#{i + 1 if names.first(i).include?(name)}_#{ident(name)}" }
        boxes = legs.zip(ids).each.with_index(1).flat_map do |((part, steps), id), i|
          shapes = steps.each_with_index.map do |(who, what, action), j|
            text = rows(spelled("#{who}: #{what}"), ROW)
            ["j#{id}_#{j}", action ? %(["#{text}"]) : %((["#{text}"]))]
          end
          [%(  subgraph g#{id}["#{i}. #{titled(part)}"]), "    direction TB",
           *shapes.map { |step, shape| "    #{step}#{shape}" },
           *shapes.map(&:first).each_cons(2).map { "    #{_1} --> #{_2}" },
           "  end"]
        end
        picture([TITLED, "flowchart TB", *boxes, *ids.each_cons(2).map { "  g#{_1} --> g#{_2}" }])
      end

      def life(entity)
        return stateless(entity) unless (life = life_of(entity))

        ["stateDiagram-v2", *life.states.map { %(  state "#{unmarked(it)}" as s_#{ident(it)}) },
         *(%(  state "any state" as any) if life.moves.any? { it[0].nil? }),
         *life.starts.map { "  [*] --> s_#{ident(it)}" },
         *life.moves.map do |from, to, label|
           "  #{from ? "s_#{ident(from)}" : "any"} --> s_#{ident(to)}: #{unmarked(label)}"
         end,
         *life.lost.map { "  note right of s_#{ident(it)}: nothing leads here" }].then { picture(it) }
      end

      # The map runs across and an area down: what no arrow joins, Mermaid sets beside that way, so the areas stand one
      # under another and what an area defines in a row. A row of areas would be too wide for the page to be read.
      # Whoever belongs to a place and is not on the map otherwise is drawn too, as a tie needs both its ends: without
      # a node Mermaid would show the id.
      def chart(scope = nil)
        map    = chart_of(scope)
        drawn  = map.areas.flat_map(&:last)
        let_in = map.ties.map { |from, *| intro(from) }.uniq - drawn
        ["flowchart LR",
         *[*drawn, *let_in].group_by(&:area).flat_map do |area, found|
           body = found.map { node(it) }
           next body unless area

           [%(  subgraph a_#{ident(area)}["#{spelled(area)}"]), "    direction TB", *body.map { "  #{it}" }, "  end"]
         end,
         *map.ties.map do |from, to, label, dotted|
           %(  n_#{ident(from)} #{dotted ? "-." : "--"} "#{spelled(label)}" #{dotted ? ".->" : "-->"} n_#{ident(to)})
         end].then { picture(it) }
      end

      # An entity on the map: its name and, each on a row of its own, that it is a place, its roles and its marks. A
      # role that belongs to a place stands there by its name alone, with the round corners of whoever acts. The space
      # after the word of a mark (in, of) is an ordinary one, so only a name with a space holds any other.
      def node(line)
        played = line.word == :actor ? roles(line.name).map { unbroken(it) } : []
        label  = [unbroken(line.name), *("place" if line.word == :place), *("as #{played.join(", ")}" if played.any?),
                  *marks(line).map { unbroken(it).sub("\u00a0", " ") }].join("<br/>")
        shape  = %i[actor role].include?(line.word) ? %((["#{label}"])) : %(["#{label}"])
        "  n_#{ident(line.name)}#{shape}"
      end

      def matrix
        columns, rows = grid
        ["| area | action | | #{columns.map { sentence(it) }.join(" | ")} |", "|---|---|---|#{"---|" * columns.size}",
         *rows.map do |doing, marks|
           "| #{sentence(doing.area)} | #{cell(doing.name)} | #{sentence(doing.text)} | #{marks.join(" | ")} |"
         end]
      end

      # Every diagram of the spec as one Markdown document.
      def album
        product = lines(:product).first
        fence   = ->(text) { ["```mermaid", text, "```", ""] }
        goal    = ->(line) { "As #{sentence(line.args[1])}: #{sentence(line.text)}" }
        stories = lines(:scenario).group_by(&:area).flat_map do |area, found|
          ["### #{sentence(area || "across areas")}", "",
           *found.flat_map { ["#### #{sentence(it.name)}", "", goal.(it), "", *fence.(sequence(it)), *left_out(it)] }]
        end
        trips = lines(:journey).flat_map { ["### #{sentence(it.name)}", "", goal.(it), "", *fence.(strip(it))] }
        ["# #{sentence(product.name)}: diagrams", "",
         "Drawn from the spec by `draw`. Do not edit this file: change the spec and draw again.", "",
         "## Map", "", "What lives where, whose it is and what it has.", "", *fence.(chart),
         "## Who may do what", "",
         "`yes`: no condition of its own. `if`: only under a condition. Empty: never. The conditions, the `never` " \
         "lines and the gate of the place are in `who ACTION`.", "", *matrix, "",
         *(["## States", "", *living.flat_map { ["### #{sentence(it.name)}", "", *fence.(life(it))] }] if living.any?),
         "## Scenarios", "", *stories,
         *(["## Journeys", "", *trips] if trips.any?)].join("\n")
      end

      # Under the drawing of a scenario: for each step whose note is cut, the effects it leaves out, as the story words
      # them.
      def left_out(scenario)
        scene_of(scenario).steps.each.with_index(1).reject { |step, _| step.rest.empty? }.flat_map do |step, i|
          ["The drawing leaves out #{step.more} effect#{"s" unless step.more == 1} of step #{i} " \
           "(#{code(step.action)}):", "", *step.rest.map { "- #{sentence(it)}" }, ""]
        end
      end

      # Whether the drawing of a scenario leaves effects out.
      def cut?(scenario) = scene_of(scenario).steps.any? { it.rest.any? }

      # Text as it is shown, in a drawing, a sketch, the document and the page: in the order it was written, without
      # the characters that set what follows them in another (TURNS), and each control character but a line break
      # a space. Nothing that looks for something in a text may come before this.
      def legible(text) = text.to_s.delete(TURNS).gsub(CONTROL, " ")

      # The same on one line: each line break, with the space around it, as one space.
      def flat(text) = legible(text.to_s.gsub(BREAK, " "))

      # A name or a sentence as Markdown text, on a line of its own, in a heading or in a cell of a table: flat, no
      # space at either end, a backslash before each character that Markdown reads. A plain word stays as written.
      def sentence(text)
        said = flat(text).strip
        said.match?(PLAIN_WORD) ? said : said.gsub(MARKDOWN_MARKS) { "\\#{it}" }
      end

      # A name as a code span in a line of Markdown: between more backticks than stand together in the name, so that
      # none of them ends it, and with a space inside each end where the name itself starts or ends with one, or has
      # a space at both ends, of which Markdown drops one each.
      def code(name)
        text = flat(name)
        ends = "`" * (text.scan(/`+/).map(&:size).max.to_i + 1)
        edge = " " if text.match?(/\A`|`\z|\A .*[^ ].* \z/)
        "#{ends}#{edge}#{text}#{edge}#{ends}"
      end

      # A name as a code span in a cell of a Markdown table, where a pipe would end the cell, also inside the span: with
      # a backslash before each pipe. A name that has one there itself cannot be written so, and stands as text.
      def cell(name) = flat(name).include?("\\|") ? sentence(name) : code(name).gsub("|") { "\\|" }

      # A drawing from its lines, none of which reads as a style.
      def picture(lines) = lines.map { it.match?(STYLED) ? it.gsub(STYLE_WORD) { "##{it.ord};" } : it }.join("\n")

      # A label broken between words into rows of at most so many characters, as many as they show: a code is the one
      # it stands for, and a word joiner is none. A bullet at the start stands with the first word, however long.
      def rows(label, most)
        label.split.each_with_object([+""]) do |word, rows|
          fits = rows.last.empty? || rows == ["•"] || seen(rows.last) + seen(word) < most
          fits ? rows.last << (rows.last.empty? ? "" : " ") << word : rows << +word
        end.join("<br/>")
      end

      # How many characters of a label are seen.
      def seen(label) = label.gsub("#8288;", "").gsub(/#\w+;/, ".").size

      # The title of a scenario in a journey, its name and its goal: rows of ROW characters, longer where it would have
      # more than TITLE_ROWS of them.
      def titled(part)
        label = spelled("#{part.name}: #{part.text}")
        (ROW..).lazy.map { rows(label, it) }.find { it.scan("<br/>").size < TITLE_ROWS }
      end

      # Text that Mermaid shows as written and that starts nothing: no line break (a carriage return alone among them)
      # to start a line of its own, then nothing Mermaid reads as more than text (MERMAID_MARKS, DIRECTED), each
      # written as Mermaid's entity code. Nothing to show is a word joiner: Mermaid fails at an empty label.
      def inert(text)
        said = flat(text)
        return "#8288;" if said.strip.empty?

        said.gsub(MERMAID_MARKS, MERMAID_CODES).gsub(DIRECTED) { "##{it.ord};" }.sub(WRAPPED, "#58;")
      end

      # The same in a label that is HTML in the picture, where a & starts no reference to an entity: it is a code, and
      # a word joiner after it keeps it from the letters that follow, however often the text is decoded.
      def spelled(text) = inert(text).gsub(REFERENCE, "#38;#8288;")

      # A name in the picture of a life, spelled, and what is more than text there alone as Mermaid's entity codes too.
      def unmarked(text) = spelled(text).gsub(LIFE_MARKS) { "##{it.ord};" }

      # A name in a node of the map, spelled, each space a no-break one: Mermaid wraps a long label at its spaces, and
      # the end of a name would stand on a row of its own, as a mark does. The spaces come first: a zero-width one
      # (U+200B) made into a space after the spelling would set a direction (DIRECTED) that nothing looks for any more.
      def unbroken(text) = spelled(flat(text).gsub(/[[:space:]\u200b]/, "\u00a0"))

      # A name as part of a Mermaid id. A word of letters, digits and _ that starts with a letter stays as written; any
      # other name is written as _ and its bytes in hex, which no such word can be, so that two names never share an id
      # and no name can end the id and add a statement of its own. So is a word that would make its line read as a style
      # (STYLED), since an id holds no code.
      def ident(name)
        word = name.to_s
        word.match?(/\A[A-Za-z][A-Za-z0-9_]*\z/) && !word.match?(/style|classDef/) ? word : "_#{word.unpack1("H*")}"
      end
  end
end
