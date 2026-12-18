# frozen_string_literal: true

module Vademecum
  # The permission cases: from who may do what, and from nothing else, the list of what the system must pass, each
  # under a name that one test carries. A case is printed only where the names of the spec decide it; what
  # a sentence decides, or what these rules leave alone, is listed apart with its file and line, and counted. A wrong
  # case is worse than a missing one.
  class Book
    # One case: who, in the situation, tries the action, and it is carried out or not. The situation is the tokens of
    # its name, each with what it stands for (a condition [name, holds], :outside or :otherwise); the conditions are
    # those it fixes. With its words, the statements it comes from and the row of the table that gives it.
    class Case < Data.define(:action, :who, :situation, :conditions, :allowed, :words, :lines, :source)
      # The fixed parts of a name, ACTION.WHO[.SITUATION…].VERDICT: the owner's to confirm, so each stands here alone.
      JOIN      = "."
      NOT       = "not_"        # before a condition that does not hold
      PAIR      = "_"           # between another thing and its value: user_active
      OUTSIDE   = "outside"     # whoever acts does not belong to the place
      OTHERWISE = "otherwise"   # none of several possibilities holds
      VERDICTS  = { true => "allowed", false => "refused" }.freeze
      SPELLED   = /\A[\p{L}\p{N}_]+\z/   # a name of the spec that can stand in the name of a case

      def name = [action, who, *situation.map(&:first), VERDICTS.fetch(allowed)].join(JOIN)
    end
    # What these rules do not turn into cases: for whom, what it is, where it stands.
    Reading = Data.define(:action, :who, :what, :lines)
    # What one row of the table gives for one who: cases, and what is left to a reading.
    Found = Data.define(:cases, :readings) do
      def +(other) = with(cases: cases + other.cases, readings: readings + other.readings)
    end
    # One who at one action: the lines that name them, the nevers made of names and those written as sentences, the
    # place whose gate holds and the accessed_by line of it; and spend, called for each world a search looks at, which
    # throws :too_many once the worlds left to this who are spent.
    Turn = Data.define(:doing, :who, :mine, :nevers, :sentences, :place, :door, :spend)
    # One possibility of one who: its conditions, the lines that say it, and those of them with also_outside: true.
    Way = Data.define(:conditions, :lines, :outside)
    # One action: its cases, what is left to a reading, the cases set aside because a name of the spec cannot stand in
    # theirs or because one token would mean two things (each clash with what to rename), and how many allowed cases
    # stand under a never left to a reading.
    Permission = Data.define(:doing, :cases, :readings, :unspelled, :clashed, :clashes, :shaded)
    # What sets cases aside until a name is renamed: what to say, where it is said, the cases.
    Clash = Data.define(:what, :at, :cases)
    # Why the belonging an action takes is not worked out, and the statement that makes it so.
    Tangle = Data.define(:what, :line)

    # How far an action stands, from the scenarios that use it: its label in the head, its line under the action.
    STANDINGS = { in_progress: ["Of scenarios in progress", "of scenarios in progress"],
                  draft: ["Of drafts only", "of drafts only: do not build them and do not test them"],
                  none: ["Of no scenario", "of no scenario: stated as fact, and none vouches for it " \
                                           "(gap: #{GAPS.fetch(:no_scenario)})"] }.freeze
    # What a name is, with its article, in a message.
    SPOKEN = { product: "the product", area: "an area", actor: "an actor", role: "a role",
               external: "an outside service", place: "a place", define: "a thing", action: "an action",
               event: "an event", scenario: "a scenario", journey: "a journey", rule: "a rule", limit: "a limit",
               setting: "a setting" }.freeze
    TRIES = 40_000   # the worlds the searches for one who at one action may look at; past them, nothing is worked out

    # The cases of the whole spec, or of one scenario, journey or action, as a person reads them.
    def cases(name = nil)
      line   = name && case_subject(name)
      doings = line ? acted(line) : lines(:action)
      if line && doings.empty?
        return fit("", "Permission cases of :#{line.name} — #{line.word} (#{line.at}): 0, because none of its steps " \
                       "uses an action: each one is outside the system.", 4).join("\n")
      end

      found = doings.map { permission(it) }
      aside = unusable(found)
      areas = found.group_by { it.doing.area }
      body  = if line || areas.keys.compact.none? then found.flat_map { ["", *block(it)] }
              else
                areas.flat_map do |area, its|
                  where = area ? "In the area :#{area}" : "Across areas"
                  ["", "#{where} (#{count(its.sum { it.cases.size }, "case")}):",
                   *its.flat_map { ["", *block(it)] }]
                end
              end
      [*heading(line, found, aside), *body, *ending(found, aside)].join("\n")
    end

    # The cases of one action, worked out once.
    def permission(doing)
      (@permissions ||= {})[doing.name] ||= begin
        nevers = nevers(doing).map { [it.line, literals(it.line)] }
        sentences, named = nevers.partition { |_, conditions| unread(conditions, doing) }
        tangled = tangled(doing)
        found = order(doing).map { cases_of(doing, it, named, sentences.map(&:first), tangled) }.reduce(result, :+)
        told = tangled ? [] : sentences.map do |line, conditions|
          reading(doing, nil, "never #{conditions_of(line)}: #{unread(conditions, doing)}", line)
        end
        readings = (told + found.readings).uniq.group_by { [it.what, it.lines] }
          .map { |(what, lines), all| Reading.new(action: doing.name, who: all.flat_map(&:who).uniq, what:, lines:) }
        all = merged(found.cases)
        unspelled = all.reject { named_in(it).all? { it.to_s.match?(Case::SPELLED) } }
        clashes = clashes(doing, all - unspelled)
        clashed = clashes.flat_map(&:cases).uniq
        kept = all - unspelled - clashed
        Permission.new(doing:, cases: kept, readings:, unspelled:, clashed:, clashes:,
                       shaded: sentences.any? ? kept.count(&:allowed) : 0)
      end
    end

    # The actors and roles that no by: or allow names anywhere: they get no cases.
    def idle = @idle ||= acting.select { |who| lines(:action).none? { |doing| named?(doing, who) } }

    private
      def named?(doing, who) = permits_for(doing, who).any?

      def case_subject(name)
        among = names(:scenario, :journey, :action)
        return intro(name) if among.include?(name)
        raise Vademecum.unknown(name, among, "a scenario, a journey or an action") unless known?(name)

        why = sort(name) == :event ? "it happens by itself, without anybody's action, so nobody may or may not do it" :
                                     "only these have permission cases"
        raise Misuse, ":#{name} is #{where_said(name)}, not a scenario, a journey or an action: #{why}. Give one of " \
                      "those, or no name for the whole spec."
      end

      # What a name is and where it is said: "an event (accounting.rb:43)", "a state in :invoice (accounting.rb:32)".
      def where_said(name)
        line = intro(name)
        return "#{SPOKEN.fetch(line.word)} (#{line.at})" if line

        locals(name).first.then { "#{LOCAL.fetch(it.sort)} in :#{it.owner} (#{it.line.at})" }
      end

      # The actions of a story in the order their steps first use them; an action is its own.
      def acted(line) = line.word == :action ? [line] : doings_of(line)

      # Who is named, in the order of the statement; then who is not, in the order of the spec.
      def order(doing)
        named = permits(doing).flat_map(&:who).flat_map { |name| acting.select { lineage(it).include?(name) } }.uniq
        [*named, *(acting - named - idle)]
      end

      # The cases of one who, in this order: allowed, failed conditions, otherwise, the gate or also outside, never.
      # When its searches run past TRIES worlds, which conditions can hold together is not worked out: only a reading.
      def cases_of(doing, who, nevers, sentences, tangled)
        mine = permits_for(doing, who)
        return not_named(doing, who) if mine.empty?
        return result([], [reading(doing, who, tangled.what, [doing, tangled.line])]) if tangled

        place = gate(doing)
        left  = TRIES   # the worlds the searches of this who may still look at: spent only through turn.spend
        turn  = Turn.new(doing:, who:, mine:, nevers:, sentences:, place:, door: place && entry(place),
                         spend: -> { throw :too_many if (left -= 1).negative? })
        return never_belongs(turn) if turn.door && (turn.door.args & lineage(who)).empty?

        ways = mine.group_by { literals(it.line).sort_by(&:inspect) }.values.map do |all|
          Way.new(conditions: literals(all.first.line), lines: all.map(&:line),
                  outside: all.select(&:also_outside).map(&:line))
        end
        worked = catch(:too_many) do   # every search of this who runs inside, so spend throws only to here
          free    = ways.find { it.conditions.empty? }
          granted = (free ? [free] : ways).map { possibility(turn, it, false) }.reduce(result, :+)
          gated   = if !turn.door&.opts&.[](:through) then result
                    elsif mine.none?(&:also_outside) then gate_row(turn, granted.cases)
                    else outside_row(turn, ways)
                    end
          [granted, failed(turn, ways), otherwise(turn, ways), gated,
           overruled(turn, granted.cases + gated.cases.select(&:allowed))].reduce(result, :+)
        end
        worked || result([], [reading(doing, who, "too many conditions to tell which can hold together",
                                      mine.map(&:line))])
      end

      # Not named: by: or the allow lines do not name them, so they may not.
      def not_named(doing, who)
        none = doing.opts.key?(:by) ? "by: does not name them" : "no allow line names them"
        result([refused(doing, who, [], [], :not_named, [doing], ":#{who}#{unlike(doing, who)} may not: #{none}")])
      end

      # Never belongs: accessed_by of the place names neither them nor a role they are. Rule 7 refuses them; no case is
      # worked out for them, and the line says which of them never belongs.
      def never_belongs(turn)
        inside = heirs(turn.who).select { (turn.door.args & lineage(it)).any? }
        also = ", and also_outside: true lets them act from outside it" if turn.mine.any?(&:also_outside)
        result([], [reading(turn.doing, turn.who, ":#{turn.who}#{but_not(inside)} never belongs to :#{turn.place}: " \
                                                  "accessed_by does not name them#{also}",
                            [*turn.mine.map(&:line), turn.door])])
      end

      # A possibility: one allowed case, or a reading when no case stands for it. With outside, the same from outside
      # the place (also_outside: true).
      def possibility(turn, way, outside)
        why = barred(turn, way)
        return result([], [reading(turn.doing, turn.who, why, way.lines)]) if why

        result([allowed_case(turn, way, outside)])
      end

      # Why a possibility gives no allowed case, or nil: its names do not decide it, it cannot hold, a never holds
      # wherever it does, or several nevers together do.
      def barred(turn, way)
        doing, conditions = turn.doing, way.conditions
        why = unread(conditions, doing)
        return "#{why}: #{conditions_of(way.lines.first)}" if why
        return "its conditions cannot all hold at once: #{moves(doing, way.lines.first)}" unless can?(turn, conditions)

        never = turn.nevers.find { against(turn, conditions, it.last) == :always }
        return "the never at #{never.first.at} holds whenever this possibility does" if never
        return unless never_wins?(turn, conditions)

        ats = turn.nevers.reject { against(turn, conditions, it.last) == :never }.map { it.first.at }
        "the nevers at #{together(ats)} together hold whenever this possibility does"
      end

      # Whether the nevers, one or several together, hold wherever these conditions do.
      def never_wins?(turn, conditions)
        !can?(turn, conditions, turn.nevers.map { |_, never| never.map { variable(flip(it), turn.doing) } })
      end

      def allowed_case(turn, way, outside)
        doing, place, from = turn.doing, turn.place, moved_from(turn.doing)
        said  = from.one? && way.conditions.include?([from[0], true])   # if: says it already
        moved = ":#{thing_of(doing)} is #{either(from)} (from:)" unless from.empty? || said
        parts = [*moved, *way.conditions.map { spelled_out(it, doing) }, *unless_never(turn, way)].uniq
        where = place && (outside ? "also when they do not belong to :#{place}" :
                                    "they belong to :#{place} (#{door_text(place)})")
        loose = turn.sentences.map(&:at).join(", ")
        words = ":#{turn.who} may#{parts.any? ? " when #{parts.join(" and ")}" : (": no conditions" unless where)}" \
                "#{"; #{where}" if where}#{"; unless a never left to a reading holds: #{loose}" unless loose.empty?}"
        Case.new(action: doing.name, who: turn.who, conditions: way.conditions, allowed: true, words:, lines: way.lines,
                 situation: [*way.conditions.map { [token(it), it] }, *([[Case::OUTSIDE, :outside]] if outside)],
                 source: outside ? :outside : :possibility)
      end

      # The nevers that can hold where a possibility does, each once and without what the possibility already fixes;
      # a never that can hold only where another one does is left out, as that one says it.
      def unless_never(turn, way)
        doing = turn.doing
        rest = turn.nevers.filter_map do |_, never|
          (never - way.conditions).sort_by(&:inspect) if against(turn, way.conditions, never) == :sometimes
        end.uniq
        rest.reject { |more| rest.any? { it != more && (it - more).empty? } }.map do |more|
          next spelled_out(flip(more[0]), doing) if more.one?

          "not all of (#{more.map { spelled_out(it, doing) }.join(", ")})"
        end
      end

      # Failed conditions: with one possibility, each condition the names decide fails, the others as in the allowed
      # case. Whether it can fail is judged on its own, under from: and the roles.
      def failed(turn, ways)
        doing, way = turn.doing, ways.first
        decided = readable(way.conditions, doing)
        return result unless ways.one? && way.conditions.any? && can?(turn, decided) && !never_wins?(turn, decided)

        result(decided.filter_map do |condition|
          other = flip(condition)
          next unless can?(turn, [other])

          refused(doing, turn.who, [[token(other), other]], [other], :condition, way.lines,
                  ":#{turn.who}#{unlike(doing, turn.who)} may not when #{spelled_out(other, doing)}")
        end)
      end

      # Otherwise: with several possibilities, none of them holds.
      def otherwise(turn, ways)
        doing, lines = turn.doing, ways.flat_map(&:lines)
        return result if ways.size < 2 || ways.any? { it.conditions.empty? }
        if ways.any? { unread(it.conditions, doing) }
          return result([], [reading(doing, turn.who, "#{Case::OTHERWISE}: one of its possibilities is left to " \
                                                      "a reading", lines)])
        end
        return result unless can?(turn, [], ways.map { |way| way.conditions.map { variable(flip(it), doing) } })

        none = ways.map { |way| way.conditions.map { spelled_out(it, doing) }.uniq.join(" and ") }.join("; ")
        result([refused(doing, turn.who, [[Case::OTHERWISE, :otherwise]], [], :otherwise, lines,
                        ":#{turn.who}#{unlike(doing, turn.who)} may not when none of these holds: #{none}")])
      end

      # The gate: a who that may only as one who belongs to the place is refused when they do not belong.
      def gate_row(turn, granted)
        return result if granted.empty?

        result([refused(turn.doing, turn.who, [[Case::OUTSIDE, :outside]], [], :gate, granted.flat_map(&:lines).uniq,
                        ":#{turn.who}#{unlike(turn.doing, turn.who, outside: true)} may not when they do not belong " \
                        "to :#{turn.place}")])
      end

      # Also outside: a line with also_outside: true allows the same from outside the place. What the other lines allow
      # from outside is left to a reading, unless a line without conditions already lets every outsider in.
      def outside_row(turn, ways)
        outs = ways.select { it.outside.any? }.map { possibility(turn, it.with(lines: it.outside), true) }
                   .reduce(result, :+)
        loose = turn.mine.reject(&:also_outside).map(&:line)
        return outs if loose.empty? || ways.any? { it.conditions.empty? && it.outside.any? }

        outs + result([], [reading(turn.doing, turn.who, "when they do not belong to :#{turn.place}, under the lines " \
                                                         "without also_outside: true", loose)])
      end

      # Never: a never that can hold where an allowed case does wins there.
      def overruled(turn, granted)
        doing = turn.doing
        result(granted.flat_map do |kase|
          turn.nevers.filter_map do |line, never|
            next unless against(turn, kase.conditions, never) == :sometimes

            more = never - kase.conditions
            all  = kase.conditions + more
            away = ", not belonging to :#{turn.place}" if kase.source == :outside
            refused(doing, turn.who, [*kase.situation, *more.map { [token(it), it] }], all, :never, [line],
                    ":#{turn.who} may not when #{all.map { spelled_out(it, doing) }.uniq.join(" and ")}#{away}: " \
                    "never wins")
          end
        end)
      end

      def result(cases = [], readings = []) = Found.new(cases:, readings:)

      def refused(doing, who, situation, conditions, source, lines, words)
        Case.new(action: doing.name, who:, situation:, conditions:, allowed: false, words:, lines:, source:)
      end

      def reading(doing, who, what, lines)
        Reading.new(action: doing.name, who: Array(who), what:, lines: Array(lines))
      end

      # The same name from two lines, with the same conditions, is one case that cites both.
      def merged(cases)
        cases.group_by(&:name).flat_map do |_, same|
          next same unless same.map { it.conditions.sort_by(&:inspect) }.uniq.one?

          [same.first.with(lines: same.flat_map(&:lines).uniq)]
        end
      end

      # One token that would stand for two things in one action: every case that carries it is set aside.
      def clashes(doing, cases)
        cases.flat_map(&:situation).uniq.group_by(&:first).select { _2.size > 1 }.map do |token, meant|
          hit   = cases.select { |kase| kase.situation.any? { it.first == token } }
          names = meant.map(&:last).grep(Array).flat_map { Vademecum.atoms(it.first) }.grep(Symbol).uniq
          named = names.select { it.to_s == token }
          both  = meant.map { "“#{stands_for(it.last, doing)}”" }.join(" and ")
          Clash.new(what: "in :#{doing.name}, #{token} would stand for #{both}; " \
                          "rename #{syms(named.empty? ? names : named)} (#{count(hit.size, "case")})",
                    at: hit.flat_map(&:lines).uniq.map(&:at), cases: hit)
        end
      end

      def stands_for(meant, doing)
        case meant
        in :outside then "they do not belong to :#{gate(doing)}"
        in :otherwise then "none of its possibilities holds"
        else spelled_out(meant, doing)
        end
      end

      # " who is not :administrator": the roles that are also this one (is:) and may in other situations than this one,
      # so that a refusal of this one is not read as one of theirs. With outside: those that may act from outside.
      def unlike(doing, who, outside: false)
        ways = lambda do |one|
          permits_for(doing, one).select { !outside || it.also_outside }
                                 .map { literals(it.line).sort_by(&:inspect) }.uniq.sort_by(&:inspect)
        end
        but_not(heirs(who).reject { ways.(it) == ways.(who) })
      end

      def but_not(others)
        others.empty? ? "" : " who is not #{others.one? ? ":#{others[0]}" : "any of #{syms(others)}"}"
      end

      # Why the belonging an action takes is not worked out: its thing lives inside more than one place, or an in: on
      # the way up is a list. Nil when neither holds.
      def tangled(doing)
        at, seen, places = thing_of(doing), [], []
        while at && !seen.include?(at)
          seen << at
          places << at if sort(at) == :place
          up = intro(at)&.opts&.[](:in)
          if up.is_a?(Array)
            return Tangle.new(what: ":#{at} has in: a list (#{syms(up)}): which belonging it takes is not worked out",
                              line: intro(at))
          end

          at = up
        end
        return if places.size < 2

        inner, *outer = places
        within = "a place inside the place #{outer.map { ":#{it}" }.join(", inside the place ")}"
        what = inner == thing_of(doing) ? ":#{inner} is #{within}" : "its thing lives in :#{inner}, #{within}"
        Tangle.new(what: "#{what}: which belonging it takes is not worked out", line: intro(inner))
      end

      # The conditions of a line in the order it says them, each [condition, holds]: under if: each one that must hold,
      # under unless: the one that must not, or a list of them as one (all at once).
      def literals(line)
        line.opts.select { |key, _| key == :if || key == :unless }.flat_map do |key, value|
          all = Vademecum.list(value)
          next all.map { [it, true] } if key == :if

          all.empty? ? [] : [[all.size == 1 ? all.first : all, false]]
        end
      end

      def flip((condition, holds)) = [condition, !holds]
      def conditions_of(line) = line.opts.slice(:if, :unless).map { "#{_1}: #{Vademecum.literal(_2)}" }.join(", ")
      def moves(doing, line) = [*doing.opts.slice(:from).map { "from: #{Vademecum.literal(_2)}" }, conditions_of(line)]
                                 .reject(&:empty?).join(", ")
      def readable(conditions, doing) = conditions.reject { unread([it], doing) }

      # Why these conditions do not decide a case by their names; nil when they do.
      def unread(conditions, doing)
        conditions.lazy.filter_map do |condition, _|
          case condition
          in String then "a condition written as a sentence"
          in Array then "unless: a list (all at once)"
          in Hash if condition.size == 1 && condition.values.first.is_a?(Symbol) then nil
          in Hash then "a condition on another thing with a list or with several pairs"
          in :creator if crud_of(doing) == :creates then "if: :creator on the action that creates the thing"
          in Symbol if names(:setting).include?(condition) && ![true, false].include?(intro(condition).opts[:default])
            "a setting whose default is not true or false"
          else nil
          end
        end.first
      end

      # A condition in a name: its name, after not_ when it does not hold; another thing's value as user_active.
      def token((condition, holds))
        no = holds ? "" : Case::NOT
        return "#{no}#{condition}" unless condition.is_a?(Hash)

        condition.map { |other, value| "#{other}#{Case::PAIR}#{no}#{value}" }.join(Case::PAIR)
      end

      # A condition in words, holding or not. Where it does not hold, the other values of its kinds or states line, or
      # the roles that are also it. On an action that creates the thing, it is the new one.
      def spelled_out((condition, holds), doing)
        thing = thing_of(doing)
        new = "the new " if crud_of(doing) == :creates
        if holds
          return "#{new}:#{thing} is theirs (of:)" if condition == :own && new && sort(thing) != :actor

          return condition_text(condition, doing).delete_prefix("if ")
        end
        case condition
        in :creator then "they did not create it"
        in :own then sort(thing) == :actor ? "it is not about themselves" : "#{new}:#{thing} is not theirs"
        in Symbol if names(:setting).include?(condition) then "the setting :#{condition} is off"
        in Symbol then "#{new}:#{thing} is not :#{condition}#{others(thing, condition)}"
        in Hash then condition.map { |other, value| ":#{other} is not :#{value}#{others(other, value)}" }.join
        end
      end

      def others(entity, value)
        heirs = roles(entity).include?(value) ? heirs(value) : []
        if (line = values_line(entity, value)) then " (it is #{either(listed(line) - [value])})"
        elsif heirs.any? then " (#{syms(heirs)} #{heirs.one? ? "is" : "are"} also :#{value})"
        else ""
        end
      end

      # The kinds or states line of an entity that has this value: the entity has one of its values at a time.
      def values_line(entity, value) = family(entity, value).then { it if %i[kinds states].include?(it&.word) }

      # What a condition is about, for telling which conditions can hold together: [its kinds or states line, the
      # value, holds], or [[the entity, the name], true, holds] for one that holds or not on its own.
      def variable((condition, holds), doing)
        entity, value = condition.is_a?(Hash) ? condition.first : [thing_of(doing), condition]
        line = values_line(entity, value) if value.is_a?(Symbol)
        line ? [line, value, holds] : [[entity, value], true, holds]
      end

      def singles(conditions, doing) = conditions.map { [variable(it, doing)] }
      def moved_from(doing) = Vademecum.list(doing.opts[:from])

      # Whether these conditions, the clauses and from: can all hold at once, for the who of the turn and on its budget.
      def can?(turn, conditions, clauses = [])
        doing, from = turn.doing, moved_from(turn.doing)
        possible?([*([from.map { variable([it, true], doing) }] if from.any?), *singles(conditions, doing), *clauses],
                  turn.spend)
      end

      # How a never made of names stands to a situation: it cannot hold there, it holds there always, or sometimes.
      def against(turn, situation, never)
        return :never unless can?(turn, situation + never)

        can?(turn, situation, [never.map { variable(flip(it), turn.doing) }]) ? :sometimes : :always
      end

      # Whether some world makes every clause true; a clause holds when one of its [key, value, holds] does. A thing
      # that has a role has every role it is (is:). Worlds are tried one key at a time, the keys with the fewest values
      # left by the clauses that name them alone first (a key that no value of fits fails at once), and given up as
      # soon as a clause that names the key cannot hold any more. The order changes how many worlds are looked at, never
      # the answer. Each world is paid for with spend, which throws :too_many once the worlds of this who are spent
      # (cases_of). Keys are numbered once, so that a world is an array of their values, nil while a key is open.
      def possible?(clauses, spend)
        return false if clauses.any?(&:empty?)

        keys   = clauses.flatten(1).map(&:first).uniq
        range  = keys.map { it.is_a?(Statement) ? listed(it) : [true, false] }   # the values each key may take
        number = keys.each_with_index.to_h
        rules  = clauses.map { |clause| clause.map { |key, value, holds| [number.fetch(key), value, holds] } }
        naming = keys.each_index.map { |i| rules.select { |rule| rule.any? { it.first == i } } }
        up     = keys.map { |key| roles_above(key).filter_map { number[it] } }   # the roles this one is
        down   = keys.each_index.map { |i| keys.each_index.select { up[it].include?(i) } }
        alone  = rules.select { |rule| rule.all? { it.first == rule.first.first } }.group_by { it.first.first }
        left   = keys.each_index.map do |i|   # how many of its values the clauses that name the key alone leave
          lone = alone.fetch(i, [])
          range[i].count { |value| lone.all? { |rule| rule.any? { |_, named, holds| (value == named) == holds } } }
        end
        order  = keys.each_index.sort_by { [left[it], it] }
        world  = Array.new(keys.size)
        fits   = lambda do |i|
          naming[i].all? { |rule| rule.any? { |j, value, holds| world[j].nil? || (world[j] == value) == holds } } &&
            (world[i] == true ? up[i].none? { world[it] == false } : down[i].none? { world[it] == true })
        end
        search = lambda do |depth|
          next true if depth == order.size

          i = order[depth]
          range[i].any? do |value|
            spend.()
            world[i] = value
            fits.(i) && search.(depth + 1)
          end || (world[i] = nil)
        end
        search.(0)
      end

      # For a role of a thing, [thing, role] for each role it is (is:); none for any other key.
      def roles_above(key)
        return [] unless key.is_a?(Array) && sort(key[1]) == :role

        lineage(key[1]).drop(1).map { [key[0], it] }
      end

      # The names of the spec that stand in the name of a case.
      def named_in(kase) = [kase.action, kase.who, *Vademecum.atoms(kase.conditions.map(&:first))].grep(Symbol)

      # What makes the names of cases unusable, once for the whole view: a name of the spec that cannot stand in one,
      # and one token with two meanings in one action. Never an ordinal.
      def unusable(found)
        unspelled = found.flat_map(&:unspelled)
        wrong = unspelled.flat_map { named_in(it) }.uniq.reject { it.to_s.match?(Case::SPELLED) }
        wrong.map do |name|
          hit = unspelled.select { named_in(it).include?(name) }
          Clash.new(what: ":#{name} — #{where_said(name)}: only letters, digits and _ can stand in the name of a " \
                          "case; rename it (#{count(hit.size, "case")})", at: [], cases: hit)
        end + found.flat_map(&:clashes)
      end

      def count(size, one, many = "#{one}s") = "#{size} #{size == 1 ? one : many}"
      def together(them) = [*them[..-3], them.last(2).join(" and ")].join(", ")   # "a, b and c"
      def article(word) = "#{word.match?(/\A[aeiou]/i) ? "an" : "a"} #{word}"

      def heading(line, found, aside)
        all = found.flat_map(&:cases)
        yes, shaded = all.count(&:allowed), found.sum(&:shaded)
        allowed, refused = Case::VERDICTS.values_at(true, false)
        whom = acting - idle
        title = line ? ":#{line.name} — #{line.word} (#{line.at})" : ":#{lines(:product).first.name}"
        those = ", for #{together(whom.map { ":#{it}" })}" if !line && whom.any?
        from = line&.word == :action ? "" : " from #{count(found.size, "action")}#{those}"
        through = line&.word == :journey && parts_of(line).each.with_index(1).map do |part, i|
          "#{i}. :#{part.name}#{" (status: :#{mark(part)})" if mark(part)}"
        end
        standings = STANDINGS.keys.filter_map do |mark|
          its = found.select { standing(it.doing.name) == mark }
          "#{STANDINGS.fetch(mark).first}: #{count(its.sum { it.cases.size }, "case")}, " \
            "from #{count(its.size, "action")}." if its.any?
        end
        asked = found.any? { asked_near(it.doing).any? }
        [*fit("", "Permission cases of #{title}: #{count(all.size, "case")}#{from}: #{yes} #{allowed}" \
                  "#{" (#{shaded} of them under a never left to a reading)" if shaded.positive?}, " \
                  "#{all.size - yes} #{refused}. Left to a reading: #{found.sum { it.readings.size }}.", 4),
         *(line && mark_line(line)&.then { fit("  ", it.strip, 4) }),
         *(fit("  ", "through: #{through.join(", ")}", 4) if through),
         *standings,
         *fit("", "Write one test per case, with its name in the test's title or in a comment. The one named tries " \
                  "the action in the situation its words give (the name carries only part of it), and the system " \
                  "carries it out (#{allowed}) or does not (#{refused}). #{article(refused).capitalize} case starts " \
                  "from #{article(allowed)} case of the same action and makes true what its words say; whatever " \
                  "they do not name stays as in that #{allowed} case, as far as the spec lets it. Its test counts " \
                  "only next to a passing test of that #{allowed} case.", 4),
         *(fit("", "The one named is that actor, or has that role and the roles it is (is:), and no other role.", 4) if
           names(:role).any?),
         *(fit("", "A question under an action holds all its cases until the owner answers.", 4) if asked),
         *("Names that cannot be used: #{aside.size}." if aside.any?)]
      end

      # One action: what it is and how far it stands, its cases, the questions about it.
      def block(permission)
        doing, found = permission.doing, permission.cases
        width, column = column(found, doing)
        [*fit("", ":#{doing.name} — #{doing.text}; #{does(doing)}", 4, doing.at),
         *STANDINGS[standing(doing.name)]&.then { fit("    ", it.last, 6) },
         *no_case(permission)&.then { "    #{it}" },
         *(fit("    ", none_allowed(permission), 6) if found.any? && found.none?(&:allowed)),
         *(set_aside(permission).flat_map { fit("    ", it, 6) } if found.any?(&:allowed)),
         *found.flat_map do |kase|
           at = located(kase, doing)
           column.include?(kase) ? [row(kase, width, at)] : ["  #{kase.name}", *fit(" " * 6, kase.words, 6, at)]
         end, *asked_near(doing)]
      end

      # An action with no case at all: its cases stand under names that cannot be used, or it is left to a reading.
      def no_case(permission)
        return if permission.cases.any?
        if (permission.unspelled + permission.clashed).any?
          return "no case: its cases stand under names that cannot be used (see the end)"
        end

        "no case: left to a reading (see the end)" if permission.readings.any?
      end

      def none_allowed(permission)
        allowed = Case::VERDICTS.fetch(true)
        if (permission.unspelled + permission.clashed).any?(&:allowed)
          "its #{allowed} case stands under a name that cannot be used (see the end)"
        else "no #{allowed} case: a refusal alone passes on a system that does nothing"
        end
      end

      # Who has refusals here and no allowed case, because theirs stands under a name that cannot be used.
      def set_aside(permission)
        allowed = Case::VERDICTS.fetch(true)
        (permission.unspelled + permission.clashed).select(&:allowed).map(&:who).uniq.filter_map do |who|
          mine = permission.cases.select { it.who == who }
          "for :#{who}, the #{allowed} case stands under a name that cannot be used (see the end)" if
            mine.any? && mine.none?(&:allowed)
        end
      end

      # The width of the names, and the cases that stand on one row at it: the width that puts the most of them on one
      # row, so that a name that wraps does not widen it.
      def column(cases, doing)
        cases.map { it.name.size }.uniq.map do |width|
          [width, cases.select { it.name.size <= width && row(it, width, located(it, doing)).size <= WIDE }]
        end.max_by { |width, fits| [fits.size, -width] } || [0, []]
      end

      def row(kase, width, at) = "  #{kase.name.ljust(width)}  #{kase.words}#{"   (#{at.join(", ")})" if at}"
      def located(kase, doing) = kase.lines.all? { it.equal?(doing) } ? nil : kase.lines.map(&:at).uniq

      # The questions about the action, in full, each with its answer recommended or assumed; how many are about what it
      # acts on, its conditions and who acts, with the commands that list them, one for each name, on rows of their own.
      def asked_near(doing)
        own   = questions_about(doing.name)
        names = [*reached([doing]), *permits(doing).flat_map(&:who),
                 *Vademecum.atoms([*permits(doing), *nevers(doing)].map { [it.ifs, it.unlesses] }).grep(Symbol)].uniq
        near  = names.to_h { |name| [name, questions_about(name).reject { |asked| own.any? { it.equal?(asked) } }] }
        more  = near.values.flatten(1).uniq(&:object_id)   # each question once
        hit   = names.select { near[it].any? }
        asked = count(more.size, "question")
        tally = if hit.one? then fit("    ", "#{asked} about :#{hit[0]} (what it acts on, a condition or who acts):", 6)
                else
                  tallies = hit.map { |name| "#{near[name].size} about :#{name}" }
                  packed("    ", [*"#{asked} about what it acts on, its conditions or who acts".split,
                                  *items(tallies, "(", "):")], 6)
                end
        [*own.flat_map do |question|
           [*fit("    ", "question about this name: #{question.text}", 6, question.at),
            *answer_lines(question).flat_map { fit("      ", it, 8) }]
         end,
         *(more.any? ? [*tally, *commands(hit.map { "vademecum about #{it}" })] : [])]
      end

      # Commands on rows of their own, never one split across two.
      def commands(point)
        point.each_with_object([]) do |command, rows|
          joined = "#{rows.last}; #{command}"
          rows.any? && joined.size <= WIDE ? rows[-1] = joined : rows << "      #{command}"
        end
      end

      # Text that fits WIDE as it stands, or else wrapped as a sketch wraps it. Where it is said, "   (file:line, …)",
      # stays one unit: at the end of the last row, or on rows of its own, broken only between two places.
      def fit(lead, text, indent = lead.size, at = nil)
        ats  = Array(at)
        tail = "   (#{ats.join(", ")})" if ats.any?
        return ["#{lead}#{text}#{tail}"] if "#{lead}#{text}#{tail}".size <= WIDE

        rows = hang(lead, text, indent)
        return rows unless tail
        return [*rows[...-1], rows.last + tail] if rows.last.size + tail.size <= WIDE

        [*rows, *packed(" " * indent, items(ats, "(", ")"), indent)]
      end

      # Units on as few rows as fit WIDE, one space between two of them, the first row after lead and the others after
      # indent spaces. A unit is never split: a list is its items, each but the last with its comma.
      def packed(lead, units, indent)
        units.reduce([]) do |rows, unit|
          next ["#{lead}#{unit}"] if rows.empty?

          joined = "#{rows.last} #{unit}"
          joined.size <= WIDE ? [*rows[...-1], joined] : [*rows, "#{" " * indent}#{unit}"]
        end
      end

      def items(list, open, close)
        list.each_with_index.map { |item, i| "#{open if i.zero?}#{item}#{i == list.size - 1 ? close : ","}" }
      end

      # What is left to a reading and the names that cannot be used, when there are any; who gets no cases; what gives
      # none.
      def ending(found, aside)
        readings = found.flat_map(&:readings)
        moved = " The state an action moves a thing from (from:) gives no case of its own: it stands in the words, " \
                "and no case is printed where it cannot hold." if found.any? { it.doing.opts.key?(:from) }
        [*(["", "Left to a reading (#{readings.size}): no case is worked out for these; read them in the spec.",
            *readings.flat_map do |reading|
              fit("  ", ":#{reading.action}#{" (#{syms(reading.who)})" if reading.who.any?} — #{reading.what}", 6,
                  reading.lines.map(&:at).uniq)
            end] if readings.any?),
         *(["", "Names that cannot be used (#{aside.size}): no case stands under them until they are renamed.",
            *aside.flat_map { fit("  ", it.what, 6, it.at) }] if aside.any?),
         "",
         *(fit("", "No cases for #{syms(idle)}: no action names #{idle.one? ? "it" : "them"} in by: or allow.", 4) if
           idle.any?),
         *fit("", "Not cases: what follows an action, rules, limits, events, who sets a setting.#{moved}", 4)]
      end
  end
end
