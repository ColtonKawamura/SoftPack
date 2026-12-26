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

const MOVIE_TEMPORARY_DIRECTORY = mktempdir(; prefix = "softpack-movies-")

convert_to_png(path_ppm::AbstractString, path_png::AbstractString) =
    (run(`ffmpeg -y -loglevel error -i $path_ppm $path_png`); path_png)

"""Record one movie from a fresh run and write the poster from its final frame."""
function record_movie_with_poster(name::AbstractString, movie_path::AbstractString,
                                  poster_path::AbstractString; size_pixels::Int, every::Int,
                                  frames_per_second::Int = 20, shading::Symbol = :ball,
                                  particles_color::Symbol = :auto, keywords...)
    isdir(dirname(movie_path)) || mkpath(dirname(movie_path))
    movie = Movie(movie_path; every = every, size_pixels = size_pixels,
                  frames_per_second = frames_per_second, shading = shading,
                  particles_color = particles_color)
    packing = pack(; movie = movie, keywords...)
    path_ppm = joinpath(MOVIE_TEMPORARY_DIRECTORY, tempname() * ".ppm")
    SoftPack.render_packing(path_ppm, packing; size_pixels = size_pixels, shading = shading,
                            particles_color = particles_color)
    convert_to_png(path_ppm, poster_path)
    println(rpad(name, 34), " steps = ", packing.steps_number, "  phi = ",
            round(packing.fraction_packing, digits = 4), "  frames = ",
            packing.control.movie_frames_number, "  -> ", movie_path)
    return packing
end

"""Record one movie from a fresh run, leaving the poster out."""
function record_movie(path::AbstractString; size_pixels::Int, every::Int,
                      frames_per_second::Int, keywords...)
    isdir(dirname(path)) || mkpath(dirname(path))
    return pack(; movie = Movie(path; every = every, size_pixels = size_pixels,
                                frames_per_second = frames_per_second),
                keywords...)
end

"""
Play one run's frames at two rates side by side: the left film at `frames_per_second_slow`
frames per second and the right at `frames_per_second_fast`, held on its last frame once it
runs out, so both columns last as long as the slow one. The frames are identical; only the
rate differs.
"""
function write_frame_rates_side_by_side(path_output::AbstractString; size_pixels::Int,
                                        every::Int, frames_per_second_slow::Int,
                                        frames_per_second_fast::Int, keywords...)
    movie_paths = Dict{Int,String}()
    frames_number = 0
    for frames_per_second in (frames_per_second_slow, 25, frames_per_second_fast)
        path = joinpath(MOVIE_TEMPORARY_DIRECTORY, "rate-$(frames_per_second).mp4")
        packing = record_movie(path; size_pixels = size_pixels, every = every,
                               frames_per_second = frames_per_second, keywords...)
        frames_number = packing.control.movie_frames_number
        movie_paths[frames_per_second] = path
        println(rpad("fps = $(frames_per_second)", 10), "frames = ", frames_number,
                "  duration = ", round(frames_number / frames_per_second, digits = 1),
                " s  size = ", round(filesize(path) / 2^20, digits = 2), " MB")
    end
    seconds_hold =
        frames_number / frames_per_second_slow - frames_number / frames_per_second_fast
    path_padded = joinpath(MOVIE_TEMPORARY_DIRECTORY,
                           "rate-$(frames_per_second_fast)-padded.mp4")
    path_slow = movie_paths[frames_per_second_slow]
    path_fast = movie_paths[frames_per_second_fast]
    run(`ffmpeg -y -loglevel error -i $path_fast -vf
         tpad=stop_mode=clone:stop_duration=$(seconds_hold)
         -r $(frames_per_second_fast) $path_padded`)
    run(`ffmpeg -y -loglevel error -i $path_slow -i $path_padded -filter_complex
         hstack=inputs=2 -r $(frames_per_second_fast) $path_output`)
    println(rpad("side by side", 10),
            "$frames_per_second_slow fps | $frames_per_second_fast fps  size = ",
            round(filesize(path_output) / 2^20, digits = 2), " MB  -> ", path_output)
    return path_output
end

const JOBS = Dict{String,Function}(
    # the default packing, the film on the benchmarks page
    "benchmarks" => () -> record_movie_with_poster(
        "benchmarks/packing",
        build_path_figure("benchmarks/packing.mp4"),
        build_path_figure("benchmarks/packing_poster.png");
        size_pixels = 800, every = 250, particles_number = 256),
    # friction through the whole compression
    "rolling_packing" => () -> record_movie_with_poster(
        "friction_model/CundallStrack/rolling_packing",
        build_path_figure("pack/options/friction_model/CundallStrack/rolling_packing.mp4"),
        build_path_figure(
            "pack/options/friction_model/CundallStrack/rolling_packing_poster.png");
        size_pixels = 800, every = 250, particles_number = 256,
        friction_model = CundallStrack()),
    # the required call on the movie page: path and every, every other setting at its
    # default
    "default_movie" => () -> record_movie_with_poster(
        "movie/default_movie",
        build_path_figure("pack/options/movie/default_movie.mp4"),
        build_path_figure("pack/options/movie/default_movie_poster.png");
        size_pixels = 640, every = 500, frames_per_second = 25),
    # the same frames played at 5 and 60 frames per second, on the frame-rate section
    "frame_rate" => () -> begin
        path_output = write_frame_rates_side_by_side(
            build_path_figure("pack/options/movie/frame_rate.mp4"); size_pixels = 560,
            every = 1_000, frames_per_second_slow = 5, frames_per_second_fast = 60)
        path_poster = build_path_figure("pack/options/movie/frame_rate_poster.png")
        run(`ffmpeg -y -loglevel error -i $path_output -frames:v 1 $path_poster`)
        println(rpad("poster", 10), "-> ", path_poster)
    end,
    # the small film on the movie page
    "short_movie" => () -> record_movie_with_poster(
        "movie/short_movie",
        build_path_figure("pack/options/movie/short_movie.mp4"),
        build_path_figure("pack/options/movie/short_movie_poster.png");
        size_pixels = 560, every = 200, particles_number = 64),
    # the compression in a walled box
    "compression" => () -> record_movie_with_poster(
        "protocol/compression",
        build_path_figure("pack/options/protocol/compression.mp4"),
        build_path_figure("pack/options/protocol/compression_poster.png");
        size_pixels = 700, every = 250, particles_number = 128, boundary = Walls()),
    # the size scale carried from frame to frame
    "polydisperse" => () -> record_movie_with_poster(
        "polydisperse",
        build_path_figure("pack/options/particles_size_distribution/polydisperse.mp4"),
        build_path_figure(
            "pack/options/particles_size_distribution/polydisperse_poster.png");
        size_pixels = 560, every = 250, particles_number = 256,
        particles_size_distribution = UniformPolydisperse(spread_diameter = 0.2),
        seed = 1),
)

const JOBS_WANTED = isempty(ARGS) ? sort(collect(keys(JOBS))) : ARGS
for name in JOBS_WANTED
    haskey(JOBS, name) ||
        error("no such movie: $name (known: $(join(sort(collect(keys(JOBS))), ", ")))")
    time_started = time()
    JOBS[name]()
    println("   took ", round(time() - time_started, digits = 1), " s")
end
