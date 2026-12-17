# frozen_string_literal: true

module Vademecum
  # Diagrams as text, derived from the spec and never drawn by hand. The text is Mermaid, which GitHub and GitLab
  # render inside Markdown: the pictures need no build step and are drawn again whenever the spec changes.
  class Book
    DRAWINGS = %i[scenario states map].freeze
    SHOWN    = 5   # effects listed under one step of a drawn scenario

    # One diagram as bare Mermaid text; with no kind, every diagram of the spec as one Markdown document.
    def draw(kind = nil, name = nil)
      case kind
      when nil       then album
      when :scenario then story(known!(name, names(:scenario, :journey), "a scenario or a journey"))
      when :states   then life(known!(name, names(*ENTITY), "an actor, a place or a thing"))
      when :map      then chart(name && known!(name, names(:area, :place), "an area or a place"))
      end
    end

    private
      def story(line) = line.word == :journey ? strip(line) : sequence(line)

      # A scenario: who asks the system for what, in order, and what follows each time. The hero stands next to the
      # system, the other actors to the left, outside services to the right.
      def sequence(scenario)
        steps   = inner(scenario, :step)
        system  = lines(:product).first.name
        doings  = steps.map { it.args[1] }.grep(Symbol).map { intro(it) }
        outside = doings.flat_map { [it.opts[:via], *effects(it).map { |effect| effect.opts[:via] }] }.compact.uniq
        people  = [*(steps.map { it.args[0] }.uniq - [scenario.args[1]]).reverse, scenario.args[1]]
        ["sequenceDiagram", *people.map { "  actor p_#{it} as #{it}" }, "  participant p_#{system} as #{system}",
         *outside.map { "  participant p_#{it} as #{it}" }, *steps.flat_map { exchange(it, scenario, system) }].join("\n")
      end

      # One step: the request, the calls to outside services, and one note with what follows. A long list of effects
      # is cut after SHOWN lines, those of the scenario's own area first; `scenario NAME` prints all of them.
      def exchange(step, scenario, system)
        who, action = step.args
        return ["  Note over p_#{who}: #{mermaid(step.text)}"] unless action.is_a?(Symbol)

        doing = intro(action)
        kind  = step.opts[:if] && " (#{Vademecum.list(step.opts[:if]).join(", ")})"
        asked = "#{action}#{kind}: #{doing.text}#{" — #{step.text}" if step.text}"
        after = effects(doing).reject { beside?(it.opts[:if], it.opts[:unless], step, doing) }
        calls, said = after.partition { it.opts[:via] }
        said  = said.sort_by.with_index { |effect, i| [effect.area == scenario.area && !effect.within ? 0 : 1, i] }
        note  = [*said.first(SHOWN).map { "• #{mermaid("#{it.text}#{when_text(it, doing)}")}" },
                 *("… and #{said.size - SHOWN} more: about #{action}" if said.size > SHOWN)].join("<br/>")
        ["  p_#{who}->>p_#{system}: #{mermaid(asked)}",
         *("  p_#{system}->>p_#{doing.opts[:via]}: #{doing.opts[:via]}" if doing.opts[:via]),
         *calls.map { "  p_#{system}->>p_#{it.opts[:via]}: #{mermaid("#{it.text}#{when_text(it, doing)}")}" },
         *("  Note right of p_#{system}: #{note}" unless said.empty?)]
      end

      # A journey: its scenarios in order, each with its steps.
      def strip(journey)
        parts = Vademecum.list(journey.opts[:through]).map { intro(it) }
        boxes = parts.each.with_index(1).flat_map do |part, i|
          steps = inner(part, :step).each_with_index.map do |step, j|
            who, action = step.args
            text = mermaid("#{who}: #{action.is_a?(Symbol) ? intro(action).text : step.text}")
            ["j_#{part.name}_#{j}", action.is_a?(Symbol) ? %(["#{text}"]) : %((["#{text}"]))]
          end
          [%(  subgraph g_#{part.name}["#{i}. #{mermaid("#{part.name}: #{part.text}")}"]), "    direction TB",
           *steps.map { |id, shape| "    #{id}#{shape}" }, *steps.map(&:first).each_cons(2).map { "    #{_1} --> #{_2}" },
           "  end"]
        end
        ["flowchart LR", *boxes, *parts.map(&:name).each_cons(2).map { "  g_#{_1} --> g_#{_2}" }].join("\n")
      end

      # The life of an entity: its states, what it starts as, and the actions and events that move it. A move that
      # names no from: starts where its condition says the entity is (`if: :state` when the action is about this
      # entity, `if: { entity: :state }` when it is about another one), otherwise in any state, so it is drawn once,
      # from a box that stands for all of them.
      def life(entity)
        states = locals.select { it.owner == entity.name && it.sort == :state }.map(&:name)
        return "not stated: :#{entity.name} has no states" if states.empty?

        moves = lines(:action, :event, :effect).select { it.opts[:changes] == entity.name && it.opts[:to] }
        edges = moves.flat_map do |line|
          doing = line.word == :effect ? (line.within || intro(line.name)) : line
          conds = Vademecum.list(line.opts[:if])
          own   = thing_of(doing) == entity.name ? conds.grep(Symbol) : []
          given = (own + conds.grep(Hash).flat_map { Vademecum.list(it[entity.name]) }) & states
          froms = (line.opts[:from] ? Vademecum.list(line.opts[:from]) : given).map { "s_#{it}" }
          label = "#{doing.name}#{" (event)" if doing.word == :event}"
          (Vademecum.list(line.opts[:to]) & states).flat_map do |to|
            (froms.empty? ? ["any"] : froms).map { "  #{it} --> s_#{to}: #{label}" }
          end
        end
        first   = initial(inner(entity, :states).find { life?(it) })
        other   = (born(entity) & states) - [first]
        reached = [first, *other, *moves.flat_map { Vademecum.list(it.opts[:to]) }]
        ["stateDiagram-v2", *states.map { %(  state "#{it}" as s_#{it}) },
         *(%(  state "any state" as any) if edges.any? { it.start_with?("  any ") }),
         "  [*] --> s_#{first}", *other.map { "  [*] --> s_#{it}" }, *edges.uniq,
         *(states - reached).map { "  note right of s_#{it}: nothing leads here" }].join("\n")
      end

      # What lives where, whose it is and what it has: the whole product, one area or one place. A place is a box
      # around what lives in it; an area is a box around its places and around its things that live nowhere.
      def chart(scope = nil)
        all   = lines(*ENTITY)
        homes = scope&.word == :area ? lines(:place).select { it.area == scope.name }.map(&:name) : [scope&.name]
        mine  = all.select { scope.nil? || it.area == scope.name || homes.include?(place_of(it.name)) }
        edges = mine.flat_map { ties(it) }
        shown = all.select { |line| mine.include?(line) || edges.any? { it[1] == line.name } }
        shown |= shown.filter_map { place_of(it.name) }.map { intro(it) }
        placed = ->(place) { shown.select { it.word != :place && place_of(it.name) == place.name } }
        box    = lambda do |place|
          [%(  subgraph n_#{place.name}["#{place.name}"]), *placed.(place).map { "  #{node(it)}" }, "  end"]
        end
        areas  = shown.reject { place_of(it.name) && it.word != :place }.group_by(&:area)
        ["flowchart LR",
         *areas.flat_map do |area, found|
           body = found.flat_map { it.word == :place ? box.(it) : [node(it)] }
           area ? [%(  subgraph a_#{area}["#{area}"]), *body.map { "  #{it}" }, "  end"] : body
         end,
         *edges.uniq.map do |from, to, label, dotted|
           %(  n_#{from} #{dotted ? "-." : "--"} "#{label}" #{dotted ? ".->" : "-->"} n_#{to})
         end].join("\n")
      end

      def node(line)
        return %(  n_#{line.name}["#{line.name}"]) unless line.word == :actor

        played = roles(line.name)
        %(  n_#{line.name}(["#{[line.name, *("as #{played.join(", ")}" if played.any?)].join("<br/>")}"]))
      end

      # The lines that leave an entity: the thing it lives in (when that is no place), whose it is, what it has.
      def ties(line)
        home = Vademecum.list(line.opts[:in]).reject { sort(it) == :place }.map { [line.name, it, "in", false] }
        of   = Vademecum.list(line.opts[:of]).map { [line.name, it, "of", true] }
        has  = inner(line).select { %i[one many].include?(it.word) && target(it) }
          .map { [line.name, target(it), [it.word, *(it.name if it.text)].join(" "), false] }
        open = inner(line, :accessed_by).reject { it.opts[:through] }
          .flat_map { |door| door.args.map { [it, line.name, "belongs", true] } }
        [*home, *of, *has, *open].select { |_, to, *| intro(to) }
      end

      # Who may do what: one row per action, one column per actor or role. The conditions are in `who ACTION`.
      def matrix
        columns = lines(:actor).flat_map { roles(it.name).empty? ? [it.name] : roles(it.name) }
        rows = lines(:action).map do |doing|
          cells = columns.map do |who|
            mine = permits(doing).select { (it.who & lineage(who)).any? }
            mine.empty? ? "" : (mine.any? { it.ifs.empty? && it.unlesses.empty? } ? "yes" : "if")
          end
          "| #{doing.area} | `#{doing.name}` | #{doing.text} | #{cells.join(" | ")} |"
        end
        ["| area | action | | #{columns.join(" | ")} |", "|---|---|---|#{"---|" * columns.size}", *rows]
      end

      # Every diagram of the spec as one Markdown document.
      def album
        product = lines(:product).first
        fence   = ->(text) { ["```mermaid", text, "```", ""] }
        living  = lines(*ENTITY).select { |line| locals.any? { it.owner == line.name && it.sort == :state } }
        stories = lines(:scenario).group_by(&:area).flat_map do |area, found|
          ["### #{area || "across areas"}", "",
           *found.flat_map { ["#### #{it.name}", "", "As #{it.args[1]}: #{it.text}", "", *fence.(sequence(it))] }]
        end
        trips = lines(:journey).flat_map { ["### #{it.name}", "", "As #{it.args[1]}: #{it.text}", "", *fence.(strip(it))] }
        ["# #{product.name}: diagrams", "",
         "Drawn from the spec by `draw`. Do not edit this file: change the spec and draw again.", "",
         "## Map", "", "What lives where, whose it is and what it has.", "", *fence.(chart),
         "## Who may do what", "",
         "`yes`: no condition of its own. `if`: only under a condition. Empty: never. The conditions, the `never` " \
         "lines and the gate of the place are in `who ACTION`.", "", *matrix, "",
         *(["## States", "", *living.flat_map { ["### #{it.name}", "", *fence.(life(it))] }] if living.any?),
         "## Scenarios", "", *stories,
         *(["## Journeys", "", *trips] if trips.any?)].join("\n")
      end

      # Text that Mermaid shows as written: no quote, semicolon or hash to end the label early, long lines broken.
      def mermaid(text)
        clean = text.to_s.gsub(/[#;"]/, "#" => "#35;", ";" => "#59;", '"' => "#quot;")
        clean.split.each_with_object([+""]) do |word, rows|
          fits = rows.last.empty? || rows.last.size + word.size < 44
          fits ? rows.last << (rows.last.empty? ? "" : " ") << word : rows << +word
        end.join("<br/>")
      end
  end
end
