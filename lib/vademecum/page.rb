# frozen_string_literal: true

module Vademecum
  # The spec as one HTML page for a browser, made of the answers and drawings of the other commands and of nothing
  # else. Each drawing stands twice: as the Mermaid text of draw, which one pinned script fetched from a CDN draws
  # when the page is opened, and as its sketch, which stays readable without that script and wherever it fails. The
  # page runs no script of its own; its policy lets the browser load that one file and no other resource. Every text
  # of the spec is escaped, so that Mermaid gets back exactly what draw prints. This file only makes the page; the
  # command line writes it (command_line.rb).
  class Book
    # The one script of the page: Mermaid's one-file build at an exact version, and the hash of that very file, which
    # the browser checks before it runs it. The version and the hash change only together; docs/visualizing.md says how.
    MERMAID = { url: "https://cdn.jsdelivr.net/npm/mermaid@11.17.2/dist/mermaid.min.js",
                integrity: "sha384-EOXBFmc3gx5mb+vn0vPvvGqACToJD24hhacX5Yx+8NUUQrHIle/Qi5Bg9o3zKwW2" }.freeze
    # What the page may load: that one script, and its own styles; no image, font, frame, connection or form.
    POLICY  = "default-src 'none'; script-src #{MERMAID[:url]}; style-src 'unsafe-inline'; base-uri 'none'; " \
              "form-action 'none'".freeze
    ESCAPES = { "&" => "&amp;", "<" => "&lt;", ">" => "&gt;", '"' => "&quot;", "'" => "&#39;" }.freeze
    # Each rule that hides something fails towards showing the sketch: without :has(), when Mermaid does not come or
    # fails on a drawing, the sketch stands; where Mermaid fails, its own picture of the error is hidden. The drawings
    # sit on a light panel in a dark scheme too, as Mermaid's own look is light. On paper a sketch is set small enough
    # for its 100 columns, and wraps rather than being cut where a line runs over.
    STYLE   = <<~CSS
      :root { color-scheme: light dark; --fg: #1b1b1b; --bg: #fcfcfa; --muted: #5d5d5a; --line: #d9d9d4;
              --box: #f2f2ee; }
      @media (prefers-color-scheme: dark) {
        :root { --fg: #e7e7e3; --bg: #171716; --muted: #a4a4a0; --line: #3b3b39; --box: #20201f; }
      }
      * { box-sizing: border-box; }
      body { max-width: 74rem; margin: 0 auto; padding: 1.5rem 1.25rem 4rem; color: var(--fg); background: var(--bg);
             font: 1rem/1.5 system-ui, -apple-system, "Segoe UI", Roboto, sans-serif; }
      h1, h2, h3, h4 { line-height: 1.25; margin: 1.75rem 0 .5rem; }
      h1 { margin-top: 0; font-size: 1.75rem; }
      h2 { padding-top: 1.25rem; border-top: 1px solid var(--line); font-size: 1.4rem; }
      h3 { font-size: 1.15rem; }
      h4 { font-size: 1rem; }
      header p { margin: .25rem 0; }
      .product { font-size: 1.1rem; }
      .made, .offline, summary { color: var(--muted); font-size: .9rem; }
      nav { margin: 1rem 0 0; padding: .5rem 0; }
      a { color: inherit; }
      ul { padding-left: 1.25rem; }
      pre, code { font-family: ui-monospace, SFMono-Regular, Menlo, Consolas, "Liberation Mono", monospace; }
      pre { margin: .5rem 0; padding: .75rem; font-size: .85rem; line-height: 1.45; background: var(--box);
            border: 1px solid var(--line); border-radius: 4px; }
      pre.answer { white-space: pre-wrap; overflow-wrap: anywhere; }
      pre.sketch { white-space: pre; overflow-x: auto; }
      figure { margin: .75rem 0; }
      .mermaid { padding: .75rem; overflow-x: auto; color: #111; background: #fff; border: 1px solid var(--line);
                 border-radius: 4px; }
      .mermaid:not([data-processed]) { block-size: 0; padding: 0; border: 0; overflow: hidden; }
      .drawing:has(.mermaid svg[aria-roledescription]:not([aria-roledescription="error"])) .sketch { display: none; }
      .mermaid:has(svg[aria-roledescription="error"]) { display: none; }
      body:has(.mermaid svg[aria-roledescription]:not([aria-roledescription="error"])) .offline { display: none; }
      details { margin: .5rem 0 1.5rem; }
      summary { cursor: pointer; }
      table { border-collapse: collapse; margin: .75rem 0; font-size: .9rem; }
      th, td { padding: .25rem .5rem; text-align: left; vertical-align: top; border: 1px solid var(--line); }
      @media print {
        :root { color-scheme: light; --fg: #000; --bg: #fff; --muted: #333; --line: #bbb; --box: #fff; }
        nav, .offline { display: none; }
        .drawing, tr { break-inside: avoid; }
        pre.sketch { font-size: 7pt; white-space: pre-wrap; overflow: visible; }   /* 100 columns on A4 or Letter */
      }
    CSS

    # The whole spec as one page; with a name, the page of that name: a scenario or a journey, an entity, an area or
    # a place, or any other name about knows. written: is when the page is written, as the page shows it.
    def page(name = nil, written:)
      line = intro(name) if name
      name.nil? || line&.word == :product ? whole(written) : one(name, line, written)
    end

    private
      # The whole spec: what it is, what waits, the map, who may do what, the lives, the scenarios and the journeys,
      # in the order of the drawn document.
      def whole(written)
        product, trips = lines(:product).first, lines(:journey)
        parts   = { "product" => "The product", "waits" => "What waits", "map" => "Map", "who-may" => "Who may do what",
                    "states" => ("States" if living.any?), "scenarios" => "Scenarios",
                    "journeys" => ("Journeys" if trips.any?) }.compact
        stories = lines(:scenario).group_by(&:area).flat_map do |area, found|
          ["<h3>#{html(area || "across areas")}</h3>", *found.map { told(it, :scenario, "h4") }]
        end
        lives   = living.map do
          [%(<article id="#{anchor(:states, it.name)}">), "<h3>#{html(it.name)}</h3>", figure(:states, it.name),
           "</article>"].join("\n")
        end
        document("#{product.name}: the spec", true,
                 ["<h1>#{html(product.name)}</h1>", %(<p class="product">#{html(product.text)}</p>), made(written)],
                 ["<nav>#{parts.map { |id, title| %(<a href="##{id}">#{title}</a>) }.join(" · ")}</nav>",
                  section("product", "The product", answer(about(product.name))),
                  section("waits", "What waits", answer(status)),
                  section("map", "Map", "<p>What lives where, whose it is and what it has.</p>", figure(:map, nil)),
                  section("who-may", "Who may do what", access_table),
                  *(section("states", "States", *lives) if lives.any?),
                  section("scenarios", "Scenarios", *(contents(lines(:scenario)) if lines(:scenario).any?), *stories),
                  *(section("journeys", "Journeys", *trips.map { told(it, :journey, "h3") }) if trips.any?)])
      end

      # One name: a scenario or a journey, with its drawing and its story; an area or a place, with its map; an entity
      # with states, with their drawing; then all about the name. A name the spec does not know stops at its answer.
      def one(name, line, written)
        story = %i[scenario journey].include?(line&.word)
        text  = story ? scenario(name) : about(name)
        drawn = if story then [figure(:scenario, name)]
                else [*(section("map", "Map", figure(:map, name)) if %i[area place].include?(line&.word)),
                      *(section("states", "States", figure(:states, name)) if living.include?(line))]
                end
        document("#{lines(:product).first.name}: #{name}", drawn.any?,
                 [%(<p class="product">#{html(product_line)}</p>), "<h1>#{html(story ? named(line) : name)}</h1>",
                  *("<p>As #{html(line.args[1])}: #{html(line.text)}</p>" if story),
                  made(written, "It shows one name of the spec; written without a name, the page holds the whole.")],
                 [*drawn, section(*(story ? ["story", "The story"] : ["about", "All about it"]), answer(text))])
      end

      # The page around its parts: the head with the policy first, the header, the parts, and the one script when
      # there is something for it to draw.
      def document(title, drawn, header, parts)
        ["<!DOCTYPE html>", %(<html lang="en">), "<head>", %(<meta charset="utf-8">),
         %(<meta http-equiv="Content-Security-Policy" content="#{POLICY}">),
         %(<meta name="referrer" content="no-referrer">),
         %(<meta name="viewport" content="width=device-width, initial-scale=1">),
         %(<meta name="color-scheme" content="light dark">), "<title>#{html(title)}</title>",
         "<style>\n#{STYLE}</style>", "</head>", "<body>", "<header>", *header, *(offline if drawn), "</header>",
         "<main>", *parts, "</main>",
         *(%(<script src="#{MERMAID[:url]}" integrity="#{MERMAID[:integrity]}" crossorigin="anonymous"></script>) if
           drawn),
         "</body>", "</html>", ""].join("\n")
      end

      def product_line = lines(:product).first.then { "#{it.name} — #{it.text}" }

      # When the page was written and from how much of the spec, and that it is written again, never edited.
      def made(written, more = nil)
        counted = ->(count, what) { "#{count} #{what}#{"s" unless count == 1}" }
        %(<p class="made">Written #{html(written)} by vademecum, from a spec of #{counted.(files.size, "file")} and ) +
          "#{counted.(said.size, "statement")}. Do not edit this page: change the spec and write it again." \
          "#{" #{more}" if more}</p>"
      end

      def offline
        host = MERMAID[:url][%r{\Ahttps://([^/]+)/}, 1]
        %(<p class="offline">The pictures are drawn by Mermaid, a script this page fetches from #{host} when it is ) +
          "opened; the request for it carries nothing of the spec. Without it, each drawing stands here as text.</p>"
      end

      def section(id, title, *body) = [%(<section id="#{id}">), "<h2>#{title}</h2>", *body, "</section>"].join("\n")

      # An answer as the command prints it. A browser drops one newline right after <pre>, so one stands there.
      def answer(text) = %(<pre class="answer">\n#{html(text)}</pre>)

      # One drawing twice: the Mermaid text of draw, for the script, and the sketch of the same kind.
      def figure(kind, name)
        [%(<figure class="drawing">), %(<div class="mermaid">#{html(draw(kind, name))}</div>),
         %(<pre class="sketch">\n#{html(sketch(kind, name))}</pre>), "</figure>"].join("\n")
      end

      # A scenario or a journey on the whole page: its title, hero and goal, its drawing, and its story: folded, but
      # open where a note in the drawing of a scenario leaves effects out, so that a cut step is not read as a whole
      # one. A journey's drawing has no effects at all, and its story stays folded.
      def told(line, kind, heading)
        open = " open" if kind == :scenario && cut?(line)
        [%(<article id="#{anchor(kind, line.name)}">), "<#{heading}>#{html(named(line))}</#{heading}>",
         "<p>As #{html(line.args[1])}: #{html(line.text)}</p>", figure(:scenario, line.name),
         "<details#{open}><summary>The story</summary>\n#{answer(scenario(line.name))}\n</details>",
         "</article>"].join("\n")
      end

      # The scenarios as links to their drawings: name and mark, hero, goal.
      def contents(stories)
        ["<ul>", *stories.map do
          %(<li><a href="##{anchor(:scenario, it.name)}">#{html(named(it))}</a> — as #{html(it.args[1])}: ) +
            "#{html(it.text)}</li>"
        end, "</ul>"].join("\n")
      end

      # Who may do what: the table of the drawn document, with the same columns, rows and cells, under the same words.
      def access_table
        columns, rows = grid
        cell = ->(tag, text) { "<#{tag}>#{html(text)}</#{tag}>" }
        ["<p><code>yes</code>: no condition of its own. <code>if</code>: only under a condition. Empty: never. The " \
         "conditions, the <code>never</code> lines and the gate of the place are in <code>who ACTION</code>.</p>",
         "<table>", "<thead>", "<tr>#{["area", "action", "", *columns].map { cell.("th", it) }.join}</tr>", "</thead>",
         "<tbody>",
         *rows.map do |doing, marks|
           "<tr>#{cell.("td", doing.area)}<td><code>#{html(doing.name)}</code></td>#{cell.("td", doing.text)}" \
             "#{marks.map { cell.("td", it) }.join}</tr>"
         end, "</tbody>", "</table>"].join("\n")
      end

      # A text or an answer of many lines as it is shown (legible), with the characters of HTML escaped.
      def html(text) = Vademecum.legible(text).gsub(/[&<>"']/, ESCAPES)

      # The id of a part: its kind and the name, each character outside [A-Za-z0-9_] written as -hex- of its code
      # point, so that two names never share an id and an id is safe in an attribute and after #.
      def anchor(kind, name) = "#{kind}-#{name.to_s.gsub(/[^A-Za-z0-9_]/) { "-#{it.ord.to_s(16)}-" }}"
  end
end
