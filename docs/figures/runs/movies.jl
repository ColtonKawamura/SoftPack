# The movies on the site that a `pack()` run itself records: the film and its poster frame
# are written together, so the poster is the last frame of the movie the page plays.
#
#   julia --project=. docs/figures/runs/movies.jl [name ...]
#
# Five movies are scripted here. The other five (the two boundary clips and their
# side-by-side, the two-disk friction pair and the shading comparison) are scenarios with a
# launched particle or a held pair, which `pack()` cannot set up: it compresses from a
# random start and exposes no initial velocity. Reproducing them needs an initial-state
# hook in the package; until then their frames are the ones already in the repository.

include(joinpath(@__DIR__, "..", "common.jl"))
using SoftPack

const MOVIE_TMP = mktempdir(; prefix = "softpack-movies-")

to_png(ppm::AbstractString, png::AbstractString) =
    (run(`ffmpeg -y -loglevel error -i $ppm $png`); png)

"""Record one movie from a fresh run and write the poster from its final frame."""
function record(name::AbstractString, movie_path::AbstractString,
                poster_path::AbstractString; size::Int, every::Int, fps::Int = 20,
                shading::Symbol = :ball, particles_color::Symbol = :auto, kwargs...)
    isdir(dirname(movie_path)) || mkpath(dirname(movie_path))
    movie = Movie(movie_path; every = every, size = size, fps = fps, shading = shading,
                  particles_color = particles_color)
    packing = pack(; movie = movie, kwargs...)
    ppm = joinpath(MOVIE_TMP, tempname() * ".ppm")
    SoftPack.render_packing(ppm, packing; size = size, shading = shading,
                            particles_color = particles_color)
    to_png(ppm, poster_path)
    println(rpad(name, 34), " steps = ", packing.steps, "  phi = ",
            round(packing.packing_fraction, digits = 4), "  frames = ",
            packing.control.movie_frame, "  -> ", movie_path)
    return packing
end

"""Record one movie from a fresh run, leaving the poster out."""
function film(path::AbstractString; size::Int, every::Int, fps::Int, kwargs...)
    isdir(dirname(path)) || mkpath(dirname(path))
    return pack(; movie = Movie(path; every = every, size = size, fps = fps), kwargs...)
end

"""
Play one run's frames at two rates side by side: the left film at `slow` frames per second
and the right at `fast`, held on its last frame once it runs out, so both columns last as
long as the slow one. The frames are identical; only the rate differs.
"""
function rates_side_by_side(out::AbstractString; size::Int, every::Int, slow::Int, fast::Int,
                            kwargs...)
    films = Dict{Int,String}()
    frames = 0
    for rate in (slow, 25, fast)
        path = joinpath(MOVIE_TMP, "rate-$(rate).mp4")
        packing = film(path; size = size, every = every, fps = rate, kwargs...)
        frames = packing.control.movie_frame
        films[rate] = path
        println(rpad("fps = $(rate)", 10), "frames = ", frames, "  duration = ",
                round(frames / rate, digits = 1), " s  size = ",
                round(filesize(path) / 2^20, digits = 2), " MB")
    end
    hold = frames / slow - frames / fast
    padded = joinpath(MOVIE_TMP, "rate-$(fast)-padded.mp4")
    run(`ffmpeg -y -loglevel error -i $(films[fast]) -vf
         tpad=stop_mode=clone:stop_duration=$(hold) -r $(fast) $padded`)
    run(`ffmpeg -y -loglevel error -i $(films[slow]) -i $padded -filter_complex
         hstack=inputs=2 -r $(fast) $out`)
    println(rpad("side by side", 10), "$slow fps | $fast fps  size = ",
            round(filesize(out) / 2^20, digits = 2), " MB  -> ", out)
    return out
end

const JOBS = Dict{String,Function}(
    # the default packing, the film on the benchmarks page
    "benchmarks" => () -> record("benchmarks/packing",
                                 figure_path("benchmarks/packing.mp4"),
                                 figure_path("benchmarks/packing_poster.png");
                                 size = 800, every = 250, particles_count = 256),
    # friction through the whole compression
    "rolling_packing" => () -> record("friction/CundallStrack/rolling_packing",
                                      figure_path("pack/options/friction/CundallStrack/rolling_packing.mp4"),
                                      figure_path("pack/options/friction/CundallStrack/rolling_packing_poster.png");
                                      size = 800, every = 250, particles_count = 256,
                                      friction = CundallStrack()),
    # the required call on the movie page: path and every, every other setting at its default
    "default_movie" => () -> record("movie/default_movie",
                                    figure_path("pack/options/movie/default_movie.mp4"),
                                    figure_path("pack/options/movie/default_movie_poster.png");
                                    size = 640, every = 500, fps = 25),
    # the same frames played at 5 and 60 frames per second, on the frame-rate section
    "frame_rate" => () -> begin
        out = rates_side_by_side(figure_path("pack/options/movie/frame_rate.mp4");
                                 size = 560, every = 1_000, slow = 5, fast = 60)
        poster = figure_path("pack/options/movie/frame_rate_poster.png")
        run(`ffmpeg -y -loglevel error -i $out -frames:v 1 $poster`)
        println(rpad("poster", 10), "-> ", poster)
    end,
    # the small film on the movie page
    "short_movie" => () -> record("movie/short_movie",
                                  figure_path("pack/options/movie/short_movie.mp4"),
                                  figure_path("pack/options/movie/short_movie_poster.png");
                                  size = 560, every = 200, particles_count = 64),
    # the compression in a walled box
    "compression" => () -> record("protocol/compression",
                                  figure_path("pack/options/protocol/compression.mp4"),
                                  figure_path("pack/options/protocol/compression_poster.png");
                                  size = 700, every = 250, particles_count = 128,
                                  boundary = Walls()),
    # the size scale carried from frame to frame
    "polydisperse" => () -> record("polydisperse",
                                   figure_path("pack/options/particles_size_distribution/polydisperse.mp4"),
                                   figure_path("pack/options/particles_size_distribution/polydisperse_poster.png");
                                   size = 560, every = 250, particles_count = 256,
                                   particles_size_distribution = UniformPolydisperse(spread = 0.2),
                                   seed = 1),
)

const WANTED = isempty(ARGS) ? sort(collect(keys(JOBS))) : ARGS
for name in WANTED
    haskey(JOBS, name) || error("no such movie: $name (known: $(join(sort(collect(keys(JOBS))), ", ")))")
    started = time()
    JOBS[name]()
    println("   took ", round(time() - started, digits = 1), " s")
end
