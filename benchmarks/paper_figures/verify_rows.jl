
# Reproduce committed benchmark rows: rebuild each run from its CSV fields, rerun it with
# the current code at one thread, and compare phi, z, rattlers, steps and convergence with
# the stored values. Rows are split across shards by index so several processes can share
# the work.
#
#   julia --project=. benchmarks/paper_figures/verify_rows.jl paper_benchmarks.csv out_0.csv
#   0 16 0 julia --project=. benchmarks/paper_figures/verify_rows.jl
#   paper_benchmarks_lambda1.csv out_l1.csv 0 1 1
#
# The last argument is 1 for the lambda = 1 set (ratio_stiffness = 1) and 0 for the paper
# set. The output has an `is_match` column per row.
using SoftPack
path_input, path_output = ARGS[1], ARGS[2]
index_shard, shards_number = parse(Int, ARGS[3]), parse(Int, ARGS[4])
is_ratio_stiffness_one = ARGS[5] == "1"
# Columns: 1 benchmark, 2 dimension, 3 law_contact, 4 coefficient_friction,
# 5 particles_number, 6 seed, 7 pressure_target, 8 fraction_packing,
# 9 contacts_number_per_particle, 10 rattlers_number, 11 steps_number, 12 converged,
# 13 seconds
lines = readlines(path_input)
rows = [split(line, ',') for line in lines[2:end] if !isempty(strip(line))]
open(path_output, "w") do io
    println(io,
            "set,index_row,benchmark,dimension,law_contact,coefficient_friction," *
            "particles_number,seed,pressure_target,fraction_packing," *
            "contacts_number_per_particle,rattlers_number,steps_number,converged,seconds," *
            "fraction_packing_new,contacts_number_per_particle_new,rattlers_number_new," *
            "steps_number_new,converged_new,seconds_new,is_match")
end
for (index_row, row) in enumerate(rows)
    (index_row - 1) % shards_number == index_shard || continue
    benchmark = row[1]
    dimension = parse(Int, row[2])
    contact_name = row[3]
    coefficient_friction_text = row[4]
    particles_number = parse(Int, row[5])
    seed = parse(Int, row[6])
    pressure_target = parse(Float64, row[7])
    options = Dict{Symbol,Any}(:dimension => dimension,
                               :particles_number => particles_number, :seed => seed,
                               :target => Pressure(pressure_target))
    options[:law_contact] = contact_name == "Hookean" ? Hookean() : Hertzian()
    # the lambda = 1 driver makes every 3D run monodisperse; the paper driver only the
    # silbert rows
    if dimension == 3 && (is_ratio_stiffness_one || benchmark == "silbert")
        options[:particles_size_distribution] = Monodisperse()
    end
    if coefficient_friction_text != "none"
        coefficient_friction = parse(Float64, coefficient_friction_text)
        options[:friction_model] = is_ratio_stiffness_one ?
            CundallStrack(coefficient_friction = coefficient_friction,
                          ratio_stiffness = 1.0) :
            CundallStrack(coefficient_friction = coefficient_friction)
    end
    time_started = time()
    packing = pack(; options...)
    seconds_elapsed = round(time() - time_started, digits = 2)
    fraction_packing_new = packing.fraction_packing
    contacts_number_per_particle_new = packing.contacts_number_per_particle
    rattlers_number_new = count(packing.is_rattler)
    steps_number_new = packing.steps_number; is_converged_new = packing.converged
    fraction_packing_old = parse(Float64, row[8])
    contacts_number_per_particle_old = parse(Float64, row[9])
    rattlers_number_old = parse(Int, row[10])
    steps_number_old = parse(Int, row[11]); is_converged_old = row[12] == "true"
    is_match = fraction_packing_new == fraction_packing_old &&
               contacts_number_per_particle_new == contacts_number_per_particle_old &&
               rattlers_number_new == rattlers_number_old &&
               steps_number_new == steps_number_old && is_converged_new == is_converged_old
    fields = vcat([is_ratio_stiffness_one ? "lambda1" : "paper", string(index_row)],
                  row[1:13],
                  [string(fraction_packing_new), string(contacts_number_per_particle_new),
                   string(rattlers_number_new), string(steps_number_new),
                   string(is_converged_new), string(seconds_elapsed), string(is_match)])
    open(path_output, "a") do io
        println(io, join(fields, ","))
        flush(io)
    end
end
println("shard $index_shard done")
