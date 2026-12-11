# Post-render step (see project: post-render in _quarto.yml): builds <output>/404.html, the page
# GitHub Pages shows for an address that does not exist.
#
# In a book project Quarto renders 404.qmd without the book's sidebar (only chapters get it). So this
# takes the rendered home page (index.html, which has the sidebar), replaces its content and title by
# those of the rendered 404.qmd, removes the home page's table of contents and "next page" link (the
# margin keeps only the "Edit this page" area, where extras/visitors.html adds the visitor counter),
# and adds <base href="site-url">: GitHub Pages serves 404.html at whatever address was asked for, so
# the relative links of index.html (./site_libs/..., ./lectures/...) must resolve from the site root.
#
# Run by Quarto; by hand: julia extras/make-404.jl (uses _book/).

outdir = get(ENV, "QUARTO_PROJECT_OUTPUT_DIR", "_book")
root = dirname(@__DIR__)
outdir = isabspath(outdir) ? outdir : joinpath(root, outdir)
index, page404 = joinpath(outdir, "index.html"), joinpath(outdir, "404.html")
if !(isfile(index) && isfile(page404))
    println("make-404.jl: no index.html or 404.html in $outdir, nothing to do")
    exit(0)
end

m = match(r"site-url:\s*\"([^\"]+)\"", read(joinpath(root, "_quarto.yml"), String))
m === nothing && error("make-404.jl: no site-url in _quarto.yml")
site = endswith(m[1], "/") ? m[1] : m[1] * "/"

src, err = read(index, String), read(page404, String)
occursin("<base href=", err) && occursin("quarto-sidebar", err) && (println("make-404.jl: 404.html is already built"); exit(0))

# the part of `s` from the first `open` to the first `close` after it (inclusive), or nothing
function span(s, open, close)
    a = findfirst(open, s); a === nothing && return nothing
    b = findnext(close, s, last(a)); b === nothing && return nothing
    return first(a):last(b)
end
replace_span(s, r, new) = s[1:prevind(s, first(r))] * new * s[nextind(s, last(r)):end]

const MAIN_OPEN = "<main class=\"content\" id=\"quarto-document-content\""
r_src, r_err = span(src, MAIN_OPEN, "</main>"), span(err, MAIN_OPEN, "</main>")
(r_src === nothing || r_err === nothing) && error("make-404.jl: no <main> element found")
out = replace_span(src, r_src, err[r_err])                                    # the content

t = match(r"<title>[^<]*</title>", err)
out = replace(out, r"<title>[^<]*</title>" => t.match; count = 1)            # the title

r = span(out, "<div id=\"quarto-margin-sidebar\"", "<!-- main -->")            # the margin: keep only
if r !== nothing                                                               # the actions area
    out = replace_span(out, r, """<div id="quarto-margin-sidebar" class="sidebar margin-sidebar">
<nav id="TOC" role="doc-toc"><div class="toc-actions"><ul></ul></div></nav>
</div>
<!-- main -->""")
end

r = span(out, "<nav class=\"page-navigation\"", "</nav>")                      # no "next page" link
r === nothing || (out = replace_span(out, r, ""))

out = replace(out, "sidebar-link active\"" => "sidebar-link\""; count = 1)    # "Welcome!" not highlighted
out = replace(out, "<head>" => "<head>\n<base href=\"$site\">"; count = 1)    # links from the site root

write(page404, out)
println("make-404.jl: wrote $page404 (with the sidebar of index.html, base $site)")
