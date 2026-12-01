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

const RENDER_TMP = mktempdir(; prefix = "softpack-renders-")

"""Convert one PPM frame to the PNG the site ships."""
function to_png(ppm::AbstractString, png::AbstractString)
    run(`ffmpeg -y -loglevel error -i $ppm $png`)
    return png
end

"""Lay pictures out side by side with ffmpeg."""
function hstack(paths::Vector{String}, out::AbstractString)
    inputs = String[]
    for p in paths
        push!(inputs, "-i", p)
    end
    run(`ffmpeg -y -loglevel error $inputs -filter_complex hstack=inputs=$(length(paths)) $out`)
    return out
end

"""Draw a finished packing, 2D or 3D, to a PNG at `size` pixels."""
function still(packing; size::Int = 800, shading::Symbol = :ball,
               particles_color::Symbol = :auto,
               markers::Union{Bool,Nothing} = nothing, rings = Int[])
    ppm = joinpath(RENDER_TMP, tempname() * ".ppm")
    SoftPack.render_packing(ppm, packing; size = size, shading = shading, markers = markers,
                   particles_color = particles_color, rings = rings)
    return ppm
end

const JOBS = String[]

"""Register one asset: a name and a function that writes it to a path."""
function asset!(name::AbstractString, draw)
    push!(JOBS, String(name))
    return name => draw
end

jobs = Dict{String,Function}()
for (name, draw) in (
    asset!("pack/packing.png", path -> to_png(still(pack(); size = 800), path)),
    asset!("pack/options/counts.png",
           path -> begin
               pictures = String[]
               for count in (64, 256, 1024)
                   push!(pictures, to_png(still(pack(particles_count = count); size = 520),
                                          joinpath(RENDER_TMP, "counts-$(count).png")))
               end
               hstack(pictures, path)
           end),
    asset!("pack/options/seeds.png",
           path -> begin
               pictures = [to_png(still(pack(particles_count = 256, seed = s); size = 620),
                                  joinpath(RENDER_TMP, "seed-$(s).png")) for s in (1, 2)]
               hstack(pictures, path)
           end),
    asset!("pack/options/dimensions.png",
           path -> begin
               two = to_png(still(pack(particles_count = 256); size = 620),
                            joinpath(RENDER_TMP, "dim-2d.png"))
               three = to_png(still(pack(dimension = 3, particles_count = 512); size = 620),
                              joinpath(RENDER_TMP, "dim-3d.png"))
               hstack([two, three], path)
           end),
    asset!("pack/options/particles_size_distribution/distributions.png",
           path -> begin
               pictures = String[]
               for (label, law) in (("mono", Monodisperse()), ("bi", Bidisperse()),
                                    ("poly", UniformPolydisperse(spread = 0.2)))
                   packing = pack(particles_count = 256, particles_size_distribution = law)
                   push!(pictures, to_png(still(packing; size = 560),
                                          joinpath(RENDER_TMP, "dist-$(label).png")))
               end
               hstack(pictures, path)
           end),
    asset!("pack/options/particles_size_distribution/bidisperse.png",
           path -> to_png(still(pack(particles_count = 256); size = 700), path)),
    asset!("pack/options/particles_size_distribution/monodisperse.png",
           path -> to_png(still(pack(particles_count = 256,
                                     particles_size_distribution = Monodisperse()); size = 700),
                          path)),
    asset!("pack/options/particles_size_distribution/polydisperse.png",
           path -> to_png(still(pack(particles_count = 256,
                                     particles_size_distribution = UniformPolydisperse(spread = 0.2),
                                     seed = 1); size = 700), path)),
    asset!("pack/options/movie/colors.png",
           path -> begin
               packing = pack(particles_count = 256,
                              particles_size_distribution = UniformPolydisperse(spread = 0.2),
                              seed = 1)
               pictures = String[]
               for (label, scheme) in (("auto", :auto), ("species", :species))
                   push!(pictures, to_png(still(packing; size = 560, particles_color = scheme),
                                          joinpath(RENDER_TMP, "colors-$(label).png")))
               end
               hstack(pictures, path)
           end),
    asset!("pack/options/initial_state/dilute.png",
           path -> to_png(still(pack(particles_count = 256, steps_max = 1); size = 800), path)),
    asset!("pack/options/rattlers/rattlers.png",
           path -> begin
               packing = pack()
               to_png(still(packing; size = 800, rings = findall(packing.rattlers)), path)
           end),
    asset!("reference/rendering_2d.png",
           path -> to_png(still(pack(particles_count = 256); size = 800), path)),
    asset!("reference/rendering_3d.png",
           path -> to_png(still(pack(dimension = 3, particles_count = 2000,
                                     target = Pressure(1e-4)); size = 800), path)),
    asset!("reference/rendering_2d_polydisperse.png",
           path -> to_png(still(pack(particles_count = 256,
                                     particles_size_distribution = UniformPolydisperse(spread = 0.2));
                                size = 800), path)),
    asset!("reference/rendering_2d_flat.png",
           path -> to_png(still(pack(particles_count = 256); size = 800, shading = :flat), path)),
    asset!("reference/rendering_2d_friction.png",
           path -> to_png(still(pack(particles_count = 256,
                                     friction = CundallStrack(friction_coefficient = 0.3));
                                size = 800), path)),
    asset!("benchmarks/packing_poster.png",
           path -> to_png(still(pack(); size = 800), path)),
)
    jobs[name] = draw
end

const WANTED = isempty(ARGS) ? sort(collect(keys(jobs))) : ARGS

for name in WANTED
    haskey(jobs, name) || error("no such asset: $name (known: $(join(sort(collect(keys(jobs))), ", ")))")
    target = figure_path(name)
    started = time()
    jobs[name](target)
    println(rpad(name, 58), " ", round(time() - started, digits = 1), " s  -> ", target)
end
