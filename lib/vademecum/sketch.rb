# frozen_string_literal: true

module Vademecum
  # The drawings as plain text, for a terminal or wherever Mermaid is not rendered. The rule: a sketch says what the
  # drawing of the same kind says, worked out by the same methods (draw.rb), and nothing the drawing does not. Two
  # exceptions, both in a scenario: the mark of a scenario the system does not do yet, and what a step does to the
  # state of a thing (from → to), as the drawing of its states shows the move. A line fits WIDE characters: long text
  # wraps under its own start, and only a single name longer than the room it has runs over.
  class Book
    WIDE  = 100      # the characters a line of a sketch fits in
    CROWD = 3        # from this many actors on, each row of a scenario starts with its actor: no column per actor
    LANE  = 10       # the least width of the column of an actor in a scenario
    ROOM  = 24       # the least room for a definition at the end of a row of who may do what; with less, it goes under
    START = "──▶ "   # before a state the life of an entity starts in

    # One sketch as plain text; with no kind, every sketch of the spec in the order of the drawn document.
    def sketch(kind = nil, name = nil)
      return sketchbook unless kind

      line = subject(kind, name)
      case kind
      when :scenario then line.word == :journey ? route(line) : lanes(line)
      when :states   then course(line)
      when :map      then tree(line)
      end
    end

    private
      # A scenario: the hero in the first column, the other actors in the order of their first step; one numbered row
      # per step, written under whoever takes it; under a step, in the column of the system, the calls to outside
      # services (→) and what follows (•). The system is named only when something stands under it. From CROWD actors
      # on, or when the columns would leave the system less than half the width, each row starts with its actor.
      def lanes(scenario)
        scene     = scene_of(scenario)
        people    = [scenario.args[1], *scene.steps.map(&:who)].uniq
        number    = scene.steps.size.to_s.size + 2                           # "12. "
        widths    = people.map { [on_row(it).size + 2, LANE].max }
        system_at = number + widths.sum
        return crowded(scenario, scene, people, number) if people.size >= CROWD || system_at > WIDE / 2

        at   = people.each_with_index.to_h { |who, i| [who, number + widths.first(i).sum] }
        head = "#{" " * number}#{people.zip(widths).map { on_row(_1).ljust(_2) }.join}"
        [*title(scenario),
         *(busy?(scene) ? hang("#{head}#{on_row(scene.system)}#{" → " if scene.outside.any?}",
                               scene.outside.join(", "), system_at + 2) : [head.rstrip]),
         *scene.steps.each.with_index(1).flat_map do |step, i|
           [*hang("#{i}.".rjust(number - 1).ljust(at[step.who]), words(step)), *after(step, system_at)]
         end, *where_else(scenario)].join("\n")
      end

      # A scenario with more actors than fit as columns: each row starts with its actor.
      def crowded(scenario, scene, people, number)
        width   = people.map { on_row(it).size }.max + 2
        text_at = number + width
        calls   = " → #{scene.outside.join(", ")}" if scene.outside.any?
        [*title(scenario), *hang(" " * number, "#{people.join(", ")}#{" → #{scene.system}#{calls}" if busy?(scene)}"),
         *scene.steps.each.with_index(1).flat_map do |step, i|
           [*hang("#{"#{i}.".rjust(number - 1)} #{on_row(step.who).ljust(width)}", words(step)),
            *after(step, text_at + 2)]
         end, *where_else(scenario)].join("\n")
      end

      # Whether anything stands under the system: a call or an effect after some step.
      def busy?(scene) = scene.steps.any? { it.via || it.calls.any? || it.said.any? }

      # What a step says: the label of the arrow, with what the action does to the state of a thing after its name;
      # or the words of a step outside the system.
      def words(step)
        return aside(step.text) unless step.action

        moves = changes(step.action)
        moves.empty? ? step.text : "#{step.action} (#{moves.join(", ")})#{step.text.delete_prefix(step.action.to_s)}"
      end

      def aside(text) = "outside the system — #{text}"

      # What an action does to the state of a thing, as the drawing of the states shows the move: thing: from → to.
      def changes(action)
        living.flat_map do |entity|
          life_of(entity).moves.select { it[2] == action.to_s }
            .map { |from, to, _| "#{entity.name}: #{state_called(from)} → #{to}" }
        end
      end

      # What follows a step, from column at: the service the action goes through, the calls, the effects said.
      def after(step, at)
        pad = " " * at
        [*("#{pad}→ #{on_row(step.via)}" if step.via),
         *step.calls.flat_map { |to, text| hang("#{pad}→ ", "#{to}: #{text}") },
         *step.said.flat_map { hang("#{pad}• ", it) },
         *("#{pad}… and #{step.more} more: about #{on_row(step.action)}" if step.more > 0)]
      end

      # The last line of a scenario: where what the sketch leaves out is said.
      def where_else(scenario) = hang("", "The conditions of each step and what stands along the way: vademecum " \
                                          "scenario #{scenario.name}", 2)

      # A journey: its scenarios in order, each with its goal, and under it its steps: who takes each and what they
      # do. Effects are left out, as in the drawing.
      def route(journey)
        legs  = legs_of(journey)
        width = legs.flat_map { |_, steps| steps.map { on_row(it[0]).size } }.max.to_i + 2
        [*title(journey), *legs.each.with_index(1).flat_map do |(part, steps), i|
          [*hang("#{i}. ", "#{named(part)}: #{part.text}"),
           *steps.flat_map { |who, what, action| hang("   #{on_row(who).ljust(width)}", action ? what : aside(what)) }]
        end].join("\n")
      end

      # The first line of a scenario or a journey: its name and mark, its hero and its goal.
      def title(line) = hang("", "#{named(line)}: as #{line.args[1]} I want #{line.text}", 2)
      def named(line) = "#{line.name}#{" (status: :#{mark(line)})" if mark(line)}"

      # The life of an entity: each state it starts in after START, then the moves as from ──action──▶ to, one row
      # as long as a move follows on, a branch on a row of its own under the state it leaves. Then the moves from
      # any state, and from states no row has reached; last, the states nothing leads to.
      def course(entity)
        return stateless(entity) unless (life = life_of(entity))

        head = "#{on_row(entity.name)}: "
        base = head.size + START.size
        rows, used = life.starts.reduce([[], []]) do |(rows, used), state|
          first = rows.empty? ? head : " " * head.size
          follow(life, state, base, base, [*rows, "#{first}#{START}#{on_row(state)}"], used)
        end
        rows, = [nil, *life.states, *life.moves.map(&:first)].reduce([rows, used]) do |(rows, used), state|
          next [rows, used] unless life.moves.any? { it[0] == state && !used.include?(it) }

          follow(life, state, base, base, [*rows, "#{" " * base}#{state_called(state)}"], used)
        end
        [*rows, *life.lost.map { "#{" " * base}#{on_row(it)} — nothing leads here" }].join("\n")
      end

      # The moves not yet written out of the state that stands last on the last row, at column at: the first goes on
      # along that row, the others start rows of their own under the state. A move that does not fit goes on from a
      # new row at column base. Returns the rows and the moves written so far.
      def follow(life, from, at, base, rows, used)
        life.moves.select { it[0] == from }.reduce([rows, used, at, false]) do |(rows, used, at, taken), move|
          next [rows, used, at, taken] if used.include?(move)

          arrow = " ──#{on_row(move[2])}──▶ #{on_row(move[1])}"
          col   = at + state_called(from).size + arrow.size <= WIDE ? at : base
          rows  = [*rows, "#{" " * col}#{state_called(from)}"] if taken || col != at
          rows, used = follow(life, move[1], rows.last.size + arrow.size - on_row(move[1]).size, base,
                              [*rows[...-1], rows.last + arrow], [*used, move])
          [rows, used, col, true]
        end.first(2)
      end

      def state_called(state) = state ? on_row(state) : "any state"   # nil: the box of the drawing for any state

      # What lives where, as an indented tree: an area holds what it defines. Beside each entity, what it lives in
      # and whose it is; under it, the ties that leave it: ──▶ what it has, ┄┄▶ what it belongs to; the tie of whoever
      # has no row here (a role, or an actor of whom the map says nothing else) stands last, with their name.
      def tree(scope)
        map   = chart_of(scope)
        drawn = map.areas.flat_map(&:last).map(&:name)
        rows  = [*map.areas.flat_map do |area, found|
          deep  = area ? 1 : 0
          items = found.flat_map do |line|
            [*hang("  " * deep, called(line, WIDE - deep * 2 - 4), deep * 2 + 4),
             *map.ties.select { it[0] == line.name }.flat_map { tie(it, deep + 1) }]
          end
          area ? ["#{on_row(area)} (area)", *items] : items
        end, *map.ties.reject { drawn.include?(it[0]) }.flat_map { tie(it, 0, named: true) }]
        rows.empty? ? "not stated: nothing lives in :#{on_row((scope || lines(:product).first).name)}" : rows.join("\n")
      end

      # An entity on the map, in the pieces its rows may end between: the words of an actor with its roles, a place or
      # a thing; then its marks, each whole unless it is longer than room.
      def called(line, room)
        name = case line.word
               when :actor then "#{line.name} (actor)#{roles(line.name).then { " as #{it.join(", ")}" if it.any? }}"
               when :place then "#{line.name} (place)"
               else line.name.to_s
               end
        told = marks(line).map { on_row(it) }
        told = [*told[...-1].map { "#{it}," }, *told.last(1)]
        [*pieces(name), *("—" if told.any?), *told.flat_map { it.size > room ? pieces(it) : [it] }]
      end

      def tie((from, to, label, dotted), depth, named: false)
        hang("  " * depth, "#{"#{from} " if named}#{dotted ? "┄┄#{label}┄┄▶" : "──#{label}──▶"} #{to}")
      end

      # Who may do what as an aligned table: one row per action, under its area; one column per actor or role; the
      # definition of the action last, or on a line of its own under the row when less than ROOM is left for it.
      def permissions
        columns, rows = grid
        name    = rows.map { on_row(it[0].name).size }.max.to_i + 4
        cells   = columns.map { [on_row(it).size, 3].max + 2 }
        text_at = name + cells.sum
        areas   = rows.any? { it[0].area }
        return "not stated: the spec has no action" if rows.empty?

        ["#{" " * name}#{columns.zip(cells).map { on_row(_1).ljust(_2) }.join}".rstrip,
         *rows.each_with_index.flat_map do |(doing, marks), i|
           row = "  #{on_row(doing.name)}".ljust(name) + marks.zip(cells).map { _1.ljust(_2) }.join
           under = doing.area ? on_row(doing.area) : "across areas"
           [*(under if areas && (i.zero? || rows[i - 1][0].area != doing.area)),
            *(WIDE - text_at < ROOM ? [row.rstrip, *hang("    ", doing.text)] : hang(row, doing.text, text_at))]
         end].join("\n")
      end

      # Every sketch of the spec, each under a heading, in the order of the drawn document.
      def sketchbook
        product = lines(:product).first
        part    = ->(title, *text) { ["── #{title} #{"─" * [WIDE - title.size - 4, 2].max}", *text, ""] }
        stories = lines(:scenario).group_by(&:area).flat_map do |area, found|
          where = area ? "area #{on_row(area)}" : "across areas"
          found.flat_map { part.("scenario #{on_row(it.name)}, #{where}", lanes(it)) }
        end
        [*hang("", "#{product.name}: the drawings of the spec as plain text; `draw` gives them in Mermaid."), "",
         *part.("map", "What lives where, whose it is and what it has.", "", tree(nil)),
         *part.("who may do what", *hang("", "`yes`: no condition of its own. `if`: only under a condition. Empty: " \
                                             "never. The conditions, the `never` lines and the gate of the place " \
                                             "are in `who ACTION`."), "", permissions),
         *living.flat_map { part.("states of #{on_row(it.name)}", course(it)) }, *stories,
         *lines(:journey).flat_map { part.("journey #{on_row(it.name)}", route(it)) }].join("\n")
      end

      # Text, or the pieces of one, in rows that fit WIDE: the first after lead, the others after indent spaces, by
      # default as many as lead has. A word longer than its row stands alone and runs over.
      def hang(lead, text, indent = lead.size)
        rows = (text.is_a?(Array) ? text : pieces(text)).each_with_object([]) do |word, done|
          room = WIDE - (done.size == 1 ? lead.size : indent)
          done.any? && done.last.size + word.size < room ? done[-1] = "#{done.last} #{word}" : done << word
        end
        return [lead.rstrip] if rows.empty?

        rows.each_with_index.map { |row, i| "#{i.zero? ? lead : " " * indent}#{row}" }
      end

      # A name set beside the texts, where no row may end: its words, one space between each two, as two spaces end
      # a column.
      def on_row(name) = pieces(name).join(" ")

      # The words of a text, between which its rows may end. A line break of any kind is a space, as in the drawing.
      def pieces(text) = flat(text).split
  end
end
