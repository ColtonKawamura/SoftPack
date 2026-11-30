#!/usr/bin/env julia
"""Regenerate and check the "Cited in" lists of the reference pages.

The lists drift by hand: a page gains a citation and the list of the key it
cites does not.  This script computes every list from the page texts, so the
lists cannot disagree with the pages.

What a list contains:

  wiki References.md      design doc marker, then the wiki pages that contain
                          "[Key]", in the section order of the wiki Home page,
                          then any link that is neither (kept as written, for
                          example the site's benchmark pages).
  site reference/references.md
                          design doc marker, then the site pages that contain
                          "[Key]", in nav order, then the kept links.

Usage (from anywhere; the paths default to the checkout this file lives in):

    julia docs/scripts/citations.jl            # check, exit 1 on drift
    julia docs/scripts/citations.jl --write    # rewrite the lists
    julia docs/scripts/citations.jl --wiki ../SoftPack.wiki

The wiki is a separate checkout; pass --wiki when it is not a sibling
directory of the SoftPack checkout.
"""

const DESIGN_DOC = "https://github.com/ColtonKawamura/SoftPack/blob/main/DECISIONS.md"
const WIKI_URL = "https://github.com/ColtonKawamura/SoftPack/wiki/"
const NOT_PAGES = ("References", "Home", "_Sidebar", "AGENTS")

"""str.splitlines() for a String: no trailing empty line after a final break.

Built from whole characters rather than byte slices: on Julia 1.12 a String
slice endpoint must be a codepoint position, but pairs() yields byte offsets.
"""
function splitlines_py(s::String)
    isempty(s) && return String[]
    out = String[]
    n = ncodeunits(s)
    chars = Char[]
    skip = false
    for (i, c) in pairs(s)
        if skip
            skip = false
            continue
        end
        crlf = c == '\r' && i < n && s[i + 1] == '\n'
        if crlf || c == Char(0x0a) || c == Char(0x0d) || c == Char(0x0b) ||
            c == Char(0x0c) || c == Char(0x1c) || c == Char(0x1d) ||
            c == Char(0x1e) || c == Char(0x85) ||
            c == Char(0x2028) || c == Char(0x2029)
            push!(out, String(chars))
            empty!(chars)
            skip = crlf
        else
            push!(chars, c)
        end
    end
    if !isempty(chars)
        push!(out, String(chars))
    end
    return out
end

"""The citation keys of docs/references.bib, in file order."""
function bib_keys(repo)
    text = read(joinpath(repo, "docs", "references.bib"), String)
    return [m[1] for m in eachmatch(r"^@\w+\{([^,]+),"m, text)]
end

"""Home page: | 8 | [Damping](Damping) | ... -> {Damping: "8"}."""
function section_order(wiki)
    order = Dict{String,String}()
    text = read(joinpath(wiki, "Home.md"), String)
    for line in splitlines_py(text)
        m = match(r"^\|\s*([0-9]+[a-c]?)\s*\|\s*\[[^\]]*\]\(([^)#]+)\)", line)
        if !isnothing(m)
            order[m[2]] = m[1]
        end
    end
    return order
end

"""(page names in sorted-file order, name => text), wiki top level only."""
function wiki_pages(wiki)
    names = String[]
    pages = Dict{String,String}()
    for name in sort(filter(fn -> endswith(fn, ".md"), readdir(wiki)))
        stem = name[1:end - 3]
        if stem in NOT_PAGES
            continue
        end
        push!(names, stem)
        pages[stem] = read(joinpath(wiki, name), String)
    end
    return names, pages
end

"""Compare two relative paths by their components, like pathlib's sort does."""
function cmp_components(a, b)
    pa = split(a, '/')
    pb = split(b, '/')
    n = min(length(pa), length(pb))
    for i in 1:n
        c = cmp(pa[i], pb[i])
        c != 0 && return c
    end
    return length(pa) - length(pb)
end

"""(page paths in nav order, path => text) for docs/src, skipping the references page."""
function site_pages(repo)
    root = joinpath(repo, "docs", "src")
    rels = String[]
    for (rootdir, _dirs, files) in walkdir(root)
        for f in files
            endswith(f, ".md") || continue
            push!(rels, replace(relpath(joinpath(rootdir, f), root), "\\" => "/"))
        end
    end
    sort!(rels, lt=(a, b) -> cmp_components(a, b) < 0)
    names = String[]
    pages = Dict{String,String}()
    for rel in rels
        startswith(rel, "reference/references") && continue
        push!(names, rel)
        pages[rel] = read(joinpath(root, rel), String)
    end
    return names, pages
end

function title_of(text::String)
    for line in splitlines_py(text)
        if startswith(line, "# ")
            return strip(line[3:end])
        end
    end
    return ""
end

"""A nav-style label: the page's first heading, else the path's stem.

An index page is labeled by its folder, which is how the nav reads
("pack", "benchmarks"); the site's root index is "Home".
"""
function page_label(path::String, text::String)
    name = split(path, '/')[end]
    stem = endswith(name, ".md") ? name[1:end - 3] : name
    if stem == "index"
        parts = split(path, '/')
        parent = length(parts) > 1 ? parts[end - 1] : ""
        return isempty(parent) ? "Home" : parent
    end
    t = title_of(text)
    if !isempty(t) && !startswith(t, '`')
        return t
    end
    return stem
end

"""Section order: 0, 1, ..., 7, 7a, 7b, 9, ... and unmatched last."""
function order_key(label::String)
    m = match(r"(\d+)([a-c]?)", label)
    if isnothing(m) || length(m.match) != length(label)
        return (99, label)
    end
    return (parse(Int, m[1]), m[2])
end

"""The links after 'Cited in:' as (label, url) pairs."""
function listed(line::String)
    if !occursin("Cited in:", line)
        return Tuple{String,String}[]
    end
    after = split(line, "Cited in:", limit=2)[2]
    return [(m[1], m[2]) for m in eachmatch(r"\[([^\]]*)\]\(([^)]+)\)", after)]
end

function suffix(pairs)
    return "Cited in: " * join(["[$label]($url)" for (label, url) in pairs], ", ") * "."
end

function rebuild(line::String, cited, keep)
    head = split(line, "Cited in:", limit=2)[1]
    head = rstrip(head)
    while endswith(head, ".")
        head = head[1:end - 1]
    end
    return head * ". " * suffix(vcat(cited, keep))
end

"""Links the script does not compute: anything outside this repo.

A wiki page link and a site page path are both regenerated, so a stale one
is dropped rather than kept.
"""
function keep_links(line::String)
    out = Tuple{String,String}[]
    for (label, url) in listed(line)
        if (startswith(url, "http://") || startswith(url, "https://")) && url != DESIGN_DOC
            push!(out, (label, url))
        end
    end
    return out
end

"""Stable insertion sort, like Python's list.sort() with a key."""
function stable_sort!(arr, by=identity)
    for i in 2:length(arr)
        v = arr[i]
        k = by(v)
        j = i - 1
        while j >= 1 && isless(k, by(arr[j]))
            arr[j + 1] = arr[j]
            j -= 1
        end
        arr[j + 1] = v
    end
    return arr
end

"""Check (and, via --write, rebuild) one references file.

Returns (good, problems, no_entry, new_text): problems name the file, line
and key that drift; no_entry are bib keys cited on the pages but absent
from the file's list; new_text is the rebuilt file.
"""
function check_file(path, names, pages, design, order, is_wiki, bibkeys)
    text = read(path, String)
    lines = splitlines_py(text)
    problems = String[]
    seen = String[]
    for i in eachindex(lines)
        m = match(r"^- \*\*\[([A-Za-z0-9_]+)\]\*\*", lines[i])
        isnothing(m) && continue
        key = m[1]
        push!(seen, key)
        want = String[]
        for p in names
            occursin("[$key]", pages[p]) && push!(want, p)
        end
        if is_wiki
            stable_sort!(want, p -> order_key(get(order, p, "")))
        else
            stable_sort!(want)
        end
        cited = Tuple{String,String}[]
        if occursin("[$key]", design)
            push!(cited, ("design doc", DESIGN_DOC))
        end
        if is_wiki
            for p in want
                section = get(order, p, "")
                sm = match(r"(\d+)([a-c]?)", section)
                if isnothing(sm) || length(sm.match) != length(section)
                    push!(cited, (page_label(p, pages[p]), p))
                else
                    push!(cited, (section, p))
                end
            end
        else
            for p in want
                push!(cited, (page_label(p, pages[p]), "../" * p))
            end
        end
        keep = keep_links(lines[i])
        new = rebuild(lines[i], cited, keep)
        if new != lines[i]
            push!(problems,
                  "$(basename(path)):$i  $key\n  now: $(strip(lines[i]))\n  want: $(strip(new))")
            lines[i] = new
        end
    end
    corpus = join((pages[p] for p in names), " ")
    no_entry = String[k for k in bibkeys if occursin("[$k]", corpus) && !(k in seen)]
    return isempty(problems), problems, no_entry, join(lines, "\n") * "\n"
end

function parse_args(args)
    repo = nothing
    wiki = nothing
    do_write = false
    i = 1
    n = length(args)
    while i <= n
        a = args[i]
        if a == "--write"
            do_write = true
        elseif a == "--repo" || a == "--wiki"
            i += 1
            if i > n
                print(stderr, "usage: citations.jl [--repo REPO] [--wiki WIKI] [--write]\n")
                exit(2)
            end
            if a == "--repo"
                repo = args[i]
            else
                wiki = args[i]
            end
        else
            print(stderr, "usage: citations.jl [--repo REPO] [--wiki WIKI] [--write]\n")
            exit(2)
        end
        i += 1
    end
    return repo, wiki, do_write
end

"""Absolute, normalized path without a trailing slash, like pathlib's resolve()."""
function canon_path(p)
    p = normpath(abspath(p))
    while p != "/" && endswith(p, "/")
        p = p[1:end - 1]
    end
    return p
end

function main()
    repo_s, wiki_s, do_write = parse_args(ARGS)
    script = abspath(@__FILE__)
    default_repo = normpath(joinpath(dirname(script), "..", ".."))
    repo = canon_path(isnothing(repo_s) ? default_repo : repo_s)
    wiki = canon_path(isnothing(wiki_s) ? joinpath(dirname(repo), "SoftPack.wiki") : wiki_s)
    if !isfile(joinpath(wiki, "References.md"))
        println(stderr, "no wiki checkout at $wiki; pass --wiki")
        return 2
    end

    bibkeys = bib_keys(repo)
    design = read(joinpath(repo, "DECISIONS.md"), String)
    order = section_order(wiki)
    wpages = wiki_pages(wiki)
    spages = site_pages(repo)

    ok = true
    for (path, (names, pages), is_wiki) in (
        (joinpath(wiki, "References.md"), wpages, true),
        (joinpath(repo, "docs", "src", "reference", "references.md"), spages, false),
    )
        good, problems, no_entry, new = check_file(path, names, pages, design, order,
                                                   is_wiki, bibkeys)
        ok = ok && good
        if !isempty(no_entry)
            println(basename(path) * ": keys from references.bib with no entry: " *
                    join(no_entry, ", "))
        end
        for p in problems
            println(p)
        end
        if do_write && !isempty(problems)
            write(path, new)
            println("rewrote $path")
        end
    end
    wcorpus = join((wpages[2][p] for p in wpages[1]), " ")
    scorpus = join((spages[2][p] for p in spages[1]), " ")
    uncited = String[k for k in bibkeys
                     if !occursin("[$k]", wcorpus) && !occursin("[$k]", scorpus) &&
                        !occursin("[$k]", design)]
    if !isempty(uncited)
        println("keys cited nowhere: " * join(uncited, ", "))
    end
    if ok
        println("Cited-in lists match the pages.")
    elseif !do_write
        println("Cited-in lists are stale; run with --write.")
        return 1
    end
    return 0
end

exit(main())
