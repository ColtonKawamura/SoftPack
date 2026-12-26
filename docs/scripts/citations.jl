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

const DESIGN_DOCUMENT_URL =
    "https://github.com/ColtonKawamura/SoftPack/blob/main/DECISIONS.md"
const WIKI_URL = "https://github.com/ColtonKawamura/SoftPack/wiki/"
const WIKI_FILES_SKIPPED = ("References", "Home", "_Sidebar", "AGENTS")

"""str.splitlines() for a String: no trailing empty line after a final break.

Built from whole characters rather than byte slices: on Julia 1.12 a String
slice endpoint must be a codepoint position, but pairs() yields byte offsets.
"""
function split_lines_like_python(text::String)
    isempty(text) && return String[]
    text_lines = String[]
    bytes_number = ncodeunits(text)
    line_characters = Char[]
    is_next_skipped = false
    for (index_byte, character) in pairs(text)
        if is_next_skipped
            is_next_skipped = false
            continue
        end
        is_windows_break = character == '\r' && index_byte < bytes_number &&
                           text[index_byte + 1] == '\n'
        if is_windows_break || character == Char(0x0a) || character == Char(0x0d) ||
           character == Char(0x0b) || character == Char(0x0c) || character == Char(0x1c) ||
           character == Char(0x1d) || character == Char(0x1e) || character == Char(0x85) ||
           character == Char(0x2028) || character == Char(0x2029)
            push!(text_lines, String(line_characters))
            empty!(line_characters)
            is_next_skipped = is_windows_break
        else
            push!(line_characters, character)
        end
    end
    if !isempty(line_characters)
        push!(text_lines, String(line_characters))
    end
    return text_lines
end

"""The citation keys of docs/references.bib, in file order."""
function read_bibliography_keys(repository_path)
    text = read(joinpath(repository_path, "docs", "references.bib"), String)
    return [key_match[1] for key_match in eachmatch(r"^@\w+\{([^,]+),"m, text)]
end

"""Home page: | 8 | [Damping](Damping) | ... -> {Damping: "8"}."""
function read_section_order(wiki_path)
    section_by_page = Dict{String,String}()
    text = read(joinpath(wiki_path, "Home.md"), String)
    for line in split_lines_like_python(text)
        row_match = match(r"^\|\s*([0-9]+[a-c]?)\s*\|\s*\[[^\]]*\]\(([^)#]+)\)", line)
        if !isnothing(row_match)
            section_by_page[row_match[2]] = row_match[1]
        end
    end
    return section_by_page
end

"""(page names in sorted-file order, name => text), wiki top level only."""
function read_wiki_pages(wiki_path)
    names = String[]
    pages = Dict{String,String}()
    for name in sort(filter(file_name -> endswith(file_name, ".md"), readdir(wiki_path)))
        page_name = name[1:end - 3]
        if page_name in WIKI_FILES_SKIPPED
            continue
        end
        push!(names, page_name)
        pages[page_name] = read(joinpath(wiki_path, name), String)
    end
    return names, pages
end

"""Compare two relative paths by their components, like pathlib's sort does."""
function compare_path_components(path_first, path_second)
    parts_first = split(path_first, '/')
    parts_second = split(path_second, '/')
    parts_number_shared = min(length(parts_first), length(parts_second))
    for index_part in 1:parts_number_shared
        comparison = cmp(parts_first[index_part], parts_second[index_part])
        comparison != 0 && return comparison
    end
    return length(parts_first) - length(parts_second)
end

"""(page paths in nav order, path => text) for docs/src, skipping the references page."""
function read_site_pages(repository_path)
    source_directory = joinpath(repository_path, "docs", "src")
    relative_paths = String[]
    for (directory, _subdirectories, files) in walkdir(source_directory)
        for file_name in files
            endswith(file_name, ".md") || continue
            push!(relative_paths,
                  replace(relpath(joinpath(directory, file_name), source_directory),
                          "\\" => "/"))
        end
    end
    sort!(relative_paths,
          lt = (path_first, path_second) -> compare_path_components(path_first,
                                                                    path_second) < 0)
    names = String[]
    pages = Dict{String,String}()
    for relative_path in relative_paths
        startswith(relative_path, "reference/references") && continue
        push!(names, relative_path)
        pages[relative_path] = read(joinpath(source_directory, relative_path), String)
    end
    return names, pages
end

function find_page_title(text::String)
    for line in split_lines_like_python(text)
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
function choose_page_label(path::String, text::String)
    name = split(path, '/')[end]
    file_stem = endswith(name, ".md") ? name[1:end - 3] : name
    if file_stem == "index"
        parts = split(path, '/')
        parent_name = length(parts) > 1 ? parts[end - 1] : ""
        return isempty(parent_name) ? "Home" : parent_name
    end
    page_title = find_page_title(text)
    if !isempty(page_title) && !startswith(page_title, '`')
        return page_title
    end
    return file_stem
end

"""Section order: 0, 1, ..., 7, 7a, 7b, 9, ... and unmatched last."""
function parse_section_key(label::String)
    label_match = match(r"(\d+)([a-c]?)", label)
    if isnothing(label_match) || length(label_match.match) != length(label)
        return (99, label)
    end
    return (parse(Int, label_match[1]), label_match[2])
end

"""The links after 'Cited in:' as (label, url) pairs."""
function parse_listed_links(line::String)
    if !occursin("Cited in:", line)
        return Tuple{String,String}[]
    end
    links_text = split(line, "Cited in:", limit=2)[2]
    return [(link_match[1], link_match[2])
            for link_match in eachmatch(r"\[([^\]]*)\]\(([^)]+)\)", links_text)]
end

function format_cited_list(links)
    return "Cited in: " * join(["[$label]($url)" for (label, url) in links], ", ") * "."
end

function rebuild_entry(line::String, cited_links, kept_links)
    entry_head = split(line, "Cited in:", limit=2)[1]
    entry_head = rstrip(entry_head)
    while endswith(entry_head, ".")
        entry_head = entry_head[1:end - 1]
    end
    return entry_head * ". " * format_cited_list(vcat(cited_links, kept_links))
end

"""Links the script does not compute: anything outside this repo.

A wiki page link and a site page path are both regenerated, so a stale one
is dropped rather than kept.
"""
function collect_kept_links(line::String)
    kept_links = Tuple{String,String}[]
    for (label, url) in parse_listed_links(line)
        if (startswith(url, "http://") || startswith(url, "https://")) &&
           url != DESIGN_DOCUMENT_URL
            push!(kept_links, (label, url))
        end
    end
    return kept_links
end

"""Stable insertion sort, like Python's list.sort() with a key."""
function sort_stably!(items, find_key=identity)
    for index_item in 2:length(items)
        item = items[index_item]
        item_key = find_key(item)
        index_slot = index_item - 1
        while index_slot >= 1 && isless(item_key, find_key(items[index_slot]))
            items[index_slot + 1] = items[index_slot]
            index_slot -= 1
        end
        items[index_slot + 1] = item
    end
    return items
end

"""Check (and, via --write, rebuild) one references file.

Returns (is_file_up_to_date, problems, keys_without_entry, text_new): problems name the
file, line and key that drift; keys_without_entry are bib keys cited on the pages but
absent from the file's list; text_new is the rebuilt file.
"""
function check_file(path, names, pages, design_text, section_by_page, is_wiki,
                    bibliography_keys)
    text = read(path, String)
    lines = split_lines_like_python(text)
    problems = String[]
    keys_seen = String[]
    for index_line in eachindex(lines)
        entry_match = match(r"^- \*\*\[([A-Za-z0-9_]+)\]\*\*", lines[index_line])
        isnothing(entry_match) && continue
        citation_key = entry_match[1]
        push!(keys_seen, citation_key)
        pages_citing = String[]
        for page_name in names
            occursin("[$citation_key]", pages[page_name]) && push!(pages_citing, page_name)
        end
        if is_wiki
            sort_stably!(pages_citing, page_name -> parse_section_key(get(section_by_page,
                                                                          page_name, "")))
        else
            sort_stably!(pages_citing)
        end
        cited_links = Tuple{String,String}[]
        if occursin("[$citation_key]", design_text)
            push!(cited_links, ("design doc", DESIGN_DOCUMENT_URL))
        end
        if is_wiki
            for page_name in pages_citing
                section = get(section_by_page, page_name, "")
                section_match = match(r"(\d+)([a-c]?)", section)
                if isnothing(section_match) ||
                   length(section_match.match) != length(section)
                    push!(cited_links,
                          (choose_page_label(page_name, pages[page_name]), page_name))
                else
                    push!(cited_links, (section, page_name))
                end
            end
        else
            for page_name in pages_citing
                push!(cited_links,
                      (choose_page_label(page_name, pages[page_name]), "../" * page_name))
            end
        end
        kept_links = collect_kept_links(lines[index_line])
        entry_new = rebuild_entry(lines[index_line], cited_links, kept_links)
        if entry_new != lines[index_line]
            push!(problems,
                  "$(basename(path)):$index_line  $citation_key\n  now: " *
                  "$(strip(lines[index_line]))\n  want: $(strip(entry_new))")
            lines[index_line] = entry_new
        end
    end
    pages_text = join((pages[page_name] for page_name in names), " ")
    keys_without_entry =
        String[citation_key for citation_key in bibliography_keys if occursin(
            "[$citation_key]", pages_text) && !(citation_key in keys_seen)]
    return isempty(problems), problems, keys_without_entry, join(lines, "\n") * "\n"
end

function parse_arguments(arguments)
    repository_path = nothing
    wiki_path = nothing
    is_write_requested = false
    index_argument = 1
    arguments_number = length(arguments)
    while index_argument <= arguments_number
        argument = arguments[index_argument]
        if argument == "--write"
            is_write_requested = true
        elseif argument == "--repo" || argument == "--wiki"
            index_argument += 1
            if index_argument > arguments_number
                print(stderr, "usage: citations.jl [--repo REPO] [--wiki WIKI] [--write]\n")
                exit(2)
            end
            if argument == "--repo"
                repository_path = arguments[index_argument]
            else
                wiki_path = arguments[index_argument]
            end
        else
            print(stderr, "usage: citations.jl [--repo REPO] [--wiki WIKI] [--write]\n")
            exit(2)
        end
        index_argument += 1
    end
    return repository_path, wiki_path, is_write_requested
end

"""Absolute, normalized path without a trailing slash, like pathlib's resolve()."""
function normalize_path(path)
    path = normpath(abspath(path))
    while path != "/" && endswith(path, "/")
        path = path[1:end - 1]
    end
    return path
end

function main()
    repository_argument, wiki_argument, is_write_requested = parse_arguments(ARGS)
    script_path = abspath(@__FILE__)
    repository_path_default = normpath(joinpath(dirname(script_path), "..", ".."))
    repository_path = normalize_path(
        isnothing(repository_argument) ? repository_path_default : repository_argument)
    wiki_path = normalize_path(isnothing(wiki_argument) ? joinpath(dirname(repository_path),
                                                                   "SoftPack.wiki") :
                               wiki_argument)
    if !isfile(joinpath(wiki_path, "References.md"))
        println(stderr, "no wiki checkout at $wiki_path; pass --wiki")
        return 2
    end

    bibliography_keys = read_bibliography_keys(repository_path)
    design_text = read(joinpath(repository_path, "DECISIONS.md"), String)
    section_by_page = read_section_order(wiki_path)
    wiki_pages = read_wiki_pages(wiki_path)
    site_pages = read_site_pages(repository_path)

    is_up_to_date = true
    for (path, (names, pages), is_wiki) in (
        (joinpath(wiki_path, "References.md"), wiki_pages, true),
        (joinpath(repository_path, "docs", "src", "reference", "references.md"), site_pages,
         false),)
        is_file_up_to_date, problems, keys_without_entry, text_new = check_file(
            path, names, pages, design_text, section_by_page, is_wiki, bibliography_keys)
        is_up_to_date = is_up_to_date && is_file_up_to_date
        if !isempty(keys_without_entry)
            println(basename(path) * ": keys from references.bib with no entry: " *
                    join(keys_without_entry, ", "))
        end
        for problem in problems
            println(problem)
        end
        if is_write_requested && !isempty(problems)
            write(path, text_new)
            println("rewrote $path")
        end
    end
    wiki_text = join((wiki_pages[2][page_name] for page_name in wiki_pages[1]), " ")
    site_text = join((site_pages[2][page_name] for page_name in site_pages[1]), " ")
    uncited =
        String[citation_key for citation_key in bibliography_keys if !occursin(
            "[$citation_key]",
            wiki_text) && !occursin("[$citation_key]",
                                    site_text) && !occursin("[$citation_key]", design_text)]
    if !isempty(uncited)
        println("keys cited nowhere: " * join(uncited, ", "))
    end
    if is_up_to_date
        println("Cited-in lists match the pages.")
    elseif !is_write_requested
        println("Cited-in lists are stale; run with --write.")
        return 1
    end
    return 0
end

exit(main())
