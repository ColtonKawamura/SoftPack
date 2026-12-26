# The still pictures on the site: every particle render the pages show, drawn by
# `render_packing` from a real `pack()` run and converted from PPM to PNG with ffmpeg.
#
#   julia --project=. docs/figures/runs/renders.jl [name ...]
#
# With no arguments it draws all of them into a temp directory and copies each picture
# over the asset the page uses; with names it draws only those (handy while iterating).

include(joinpath(@__DIR__, "..", "common.jl"))
using SoftPack
using Random: seed!

const RENDER_TEMPORARY_DIRECTORY = mktempdir(; prefix = "softpack-renders-")

"""Convert one PPM frame to the PNG the site ships."""
function convert_to_png(path_ppm::AbstractString, path_png::AbstractString)
    run(`ffmpeg -y -loglevel error -i $path_ppm $path_png`)
    return path_png
end

"""Lay pictures out side by side with ffmpeg."""
function join_pictures(paths::Vector{String}, path_output::AbstractString)
    inputs = String[]
    for path in paths
        push!(inputs, "-i", path)
    end
    run(`ffmpeg -y -loglevel error $inputs -filter_complex
         hstack=inputs=$(length(paths)) $path_output`)
    return path_output
end

"""Draw a finished packing, 2D or 3D, to a PNG at `size_pixels` pixels."""
function render_still(packing; size_pixels::Int = 800, shading::Symbol = :ball,
                      particles_color::Symbol = :auto,
                      markers::Union{Bool,Nothing} = nothing, rings = Int[])
    path_ppm = joinpath(RENDER_TEMPORARY_DIRECTORY, tempname() * ".ppm")
    SoftPack.render_packing(path_ppm, packing; size_pixels = size_pixels, shading = shading,
                            markers = markers, particles_color = particles_color,
                            rings = rings)
    return path_ppm
end

const JOBS = String[]

"""Register one asset: a name and a function that writes it to a path."""
function register_asset!(name::AbstractString, draw_asset)
    push!(JOBS, String(name))
    return name => draw_asset
end

jobs = Dict{String,Function}()
for (name, draw_asset) in (
    register_asset!("pack/packing.png", path ->
        convert_to_png(render_still(pack(); size_pixels = 800), path)),
    register_asset!("pack/options/counts.png", path -> begin
        pictures = String[]
        for particles_number in (64, 256, 1024)
            push!(pictures, convert_to_png(
                render_still(pack(particles_number = particles_number); size_pixels = 520),
                joinpath(RENDER_TEMPORARY_DIRECTORY, "counts-$(particles_number).png")))
        end
        join_pictures(pictures, path)
    end),
    register_asset!("pack/options/seeds.png", path -> begin
        pictures = [convert_to_png(
                        render_still(pack(particles_number = 256, seed = seed);
                                     size_pixels = 620),
                        joinpath(RENDER_TEMPORARY_DIRECTORY, "seed-$(seed).png"))
                    for seed in (1, 2)]
        join_pictures(pictures, path)
    end),
    register_asset!("pack/options/dimensions.png", path -> begin
        picture_2d = convert_to_png(
            render_still(pack(particles_number = 256); size_pixels = 620),
            joinpath(RENDER_TEMPORARY_DIRECTORY, "dim-2d.png"))
        picture_3d = convert_to_png(
            render_still(pack(dimension = 3, particles_number = 512); size_pixels = 620),
            joinpath(RENDER_TEMPORARY_DIRECTORY, "dim-3d.png"))
        join_pictures([picture_2d, picture_3d], path)
    end),
    register_asset!("pack/options/particles_size_distribution/distributions.png",
                    path -> begin
        pictures = String[]
        for (label, particles_size_distribution) in (
            ("mono", Monodisperse()), ("bi", Bidisperse()),
            ("poly", UniformPolydisperse(spread_diameter = 0.2)))
            packing = pack(particles_number = 256,
                           particles_size_distribution = particles_size_distribution)
            push!(pictures, convert_to_png(
                render_still(packing; size_pixels = 560),
                joinpath(RENDER_TEMPORARY_DIRECTORY, "dist-$(label).png")))
        end
        join_pictures(pictures, path)
    end),
    register_asset!("pack/options/particles_size_distribution/bidisperse.png", path ->
        convert_to_png(render_still(pack(particles_number = 256); size_pixels = 700),
                       path)),
    register_asset!("pack/options/particles_size_distribution/monodisperse.png", path ->
        convert_to_png(render_still(
            pack(particles_number = 256, particles_size_distribution = Monodisperse());
            size_pixels = 700), path)),
    register_asset!("pack/options/particles_size_distribution/polydisperse.png", path ->
        convert_to_png(render_still(
            pack(particles_number = 256,
                 particles_size_distribution = UniformPolydisperse(spread_diameter = 0.2),
                 seed = 1);
            size_pixels = 700), path)),
    register_asset!("pack/options/movie/colors.png", path -> begin
        packing = pack(particles_number = 256,
                       particles_size_distribution =
                           UniformPolydisperse(spread_diameter = 0.2),
                       seed = 1)
        pictures = String[]
        for (label, color_scheme) in (("auto", :auto), ("species", :species))
            push!(pictures, convert_to_png(
                render_still(packing; size_pixels = 560, particles_color = color_scheme),
                joinpath(RENDER_TEMPORARY_DIRECTORY, "colors-$(label).png")))
        end
        join_pictures(pictures, path)
    end),
    register_asset!("pack/options/initial_state/dilute.png", path ->
        convert_to_png(render_still(
            pack(particles_number = 256, steps_number_max = 1); size_pixels = 800), path)),
    register_asset!("pack/options/rattlers_criteria/rattlers.png", path -> begin
        packing = pack()
        convert_to_png(render_still(packing; size_pixels = 800,
                                    rings = findall(packing.is_rattler)), path)
    end),
    register_asset!("reference/rendering_2d.png", path ->
        convert_to_png(render_still(pack(particles_number = 256); size_pixels = 800),
                       path)),
    register_asset!("reference/rendering_3d.png", path ->
        convert_to_png(render_still(
            pack(dimension = 3, particles_number = 2000, target = Pressure(1e-4));
            size_pixels = 800), path)),
    register_asset!("reference/rendering_2d_polydisperse.png", path ->
        convert_to_png(render_still(
            pack(particles_number = 256,
                 particles_size_distribution = UniformPolydisperse(spread_diameter = 0.2));
            size_pixels = 800), path)),
    register_asset!("reference/rendering_2d_flat.png", path ->
        convert_to_png(render_still(pack(particles_number = 256); size_pixels = 800,
                                    shading = :flat), path)),
    register_asset!("reference/rendering_2d_friction.png", path ->
        convert_to_png(render_still(
            pack(particles_number = 256,
                 friction_model = CundallStrack(coefficient_friction = 0.3));
            size_pixels = 800), path)),
    register_asset!("benchmarks/packing_poster.png", path ->
        convert_to_png(render_still(pack(); size_pixels = 800), path)),
)
    jobs[name] = draw_asset
end

const JOBS_WANTED = isempty(ARGS) ? sort(collect(keys(jobs))) : ARGS

for name in JOBS_WANTED
    haskey(jobs, name) ||
        error("no such asset: $name (known: $(join(sort(collect(keys(jobs))), ", ")))")
    path_target = build_path_figure(name)
    time_started = time()
    jobs[name](path_target)
    println(rpad(name, 58), " ", round(time() - time_started, digits = 1), " s  -> ",
            path_target)
end
