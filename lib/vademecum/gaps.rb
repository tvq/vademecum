# frozen_string_literal: true

module Vademecum
  # Not an error: a place where the spec is silent. A sentence closes it; a question about the same name is shown next to it, for a person to judge.
  Gap = Data.define(:kind, :name, :line, :detail)

  GAPS = { uncreated: "Nobody creates the thing", no_leaving: "It is not known how one stops belonging to the place",
           open_door: "Everybody in a given role belongs to the place",
           orphans: "It is not known what happens to dependents on deletion",
           one_sided: "A link with no number on the other side", unreachable: "A state that nothing leads to",
           second_start: "A second start with no condition", unnamed: "A state or a kind without a sentence",
           no_scenario: "An action outside the scenarios" }.freeze

  class Book
    def gaps
      @gaps ||= [*uncreated, *no_leaving, *open_door, *orphans, *one_sided, *unreachable, *second_start, *unnamed,
                 *no_scenario]
    end
    def asked(gap) = lines(:question).select { Vademecum.list(it.opts[:about]).include?(gap.name) }

    # The actions and events that do this to the thing, and the effects that say so.
    def touching(key, thing) = lines(:action, :event, :effect).select { it.opts[key] == thing }

    private
      def gap(kind, name, line, detail) = Gap.new(kind:, name:, line:, detail:)

      def uncreated
        names(:place, :define).select { touching(:creates, it).empty? }
          .map { gap(:uncreated, it, intro(it), "no action, event or effect has creates: :#{it}") }
      end

      def no_leaving
        lines(:accessed_by).filter_map do |line|
          via = line.opts[:through]
          next unless via && touching(:deletes, via).empty?

          gap(:no_leaving, via, line, "whoever has :#{via} belongs to :#{line.within.name}, and nothing deletes it " \
                                      "(deletes:)")
        end
      end

      def open_door
        lines(:accessed_by).reject { it.opts[:through] }.map do |line|
          gap(:open_door, line.within.name, line, "accessed_by without through: everyone who is " \
                                                 "#{Vademecum.either(line.args.map { ":#{it}" })} belongs")
        end
      end

      def orphans
        lines(:action, :event).select { it.opts[:deletes] }.flat_map do |doing|
          gone = doing.opts[:deletes]
          said = effects(doing).flat_map { it.opts.values_at(:creates, :changes, :deletes) }
          (dependents(gone) - said).map do |thing|
            gap(:orphans, doing.name, doing,
                ":#{doing.name} deletes :#{gone}, and no effect says what happens to :#{thing}")
          end
        end
      end

      # What lives in the thing (in:), is its (of:), or points at it (one, many).
      def dependents(thing)
        held = lines(:place, :define).select { [*Vademecum.list(it.opts[:in]), *Vademecum.list(it.opts[:of])].include?(thing) }
        linked = lines(:one, :many).select { target(it) == thing }.map { it.within }
        (held + linked).map(&:name).uniq - [thing]
      end

      def target(link) = link.text ? link.opts[:is] : link.name

      def one_sided
        links = lines(:one, :many).select { target(it) }
        links.reject { |line| links.any? { target(it) == line.within.name && it.within.name == target(line) } }
          .map do |line|
            owner, other = line.within.name, target(line)
            gap(:one_sided, other, line,
                ":#{owner} has #{line.word} :#{line.name}, and :#{other} does not say how many :#{owner} may point " \
                "at it")
          end
      end

      def unreachable
        lines(:states).select { life?(it) }.flat_map do |line|
          entity = line.within.name
          reached = touching(:changes, entity).flat_map { Vademecum.list(it.opts[:to]) } + born(line.within)
          (line.args.drop(1) - reached).map do |state|
            gap(:unreachable, state, line, "no action, event or effect has to: :#{state} (a state of :#{entity})")
          end
        end
      end

      # A starts_as with no condition that names another value than the first of its list. The first one listed is
      # a start too, so the entity has two, and nothing says when it starts as which.
      def second_start
        lines(:starts_as).select { bare?(it) }.filter_map do |line|
          list = inner(line.within, :states).find { listed(it).include?(line.name) }   # there is one: it loaded
          next if listed(list).first == line.name

          first = life?(list) ? "the first state listed" : "the first value of :#{list.name} listed"
          gap(:second_start, line.name, line,
              ":#{line.within.name} starts as :#{listed(list).first}, #{first} (#{list.at}), and as :#{line.name}, " \
              "and no if: or unless: says when")
        end
      end

      def unnamed
        lines(:kinds, :states).flat_map do |line|
          values = line.args.drop(line.args[1].is_a?(String) ? 2 : 0) - line.opts.keys
          values.map { gap(:unnamed, it, line, "#{line.word} in :#{line.within.name}: :#{it} has no sentence") }
        end
      end

      def no_scenario
        used = lines(:step).map { it.args[1] }
        lines(:action).reject { used.include?(it.name) }.map { gap(:no_scenario, it.name, it, "no step uses it") }
      end
  end
end
