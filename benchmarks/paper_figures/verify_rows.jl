
# Reproduce committed benchmark rows: rebuild each run from its CSV fields, rerun it with the
# current code at one thread, and compare phi, z, rattlers, steps and convergence with the stored
# values. Rows are split across shards by index so several processes can share the work.
#
#   julia --project=. benchmarks/paper_figures/verify_rows.jl paper_benchmarks.csv out_0.csv 0 16 0
#   julia --project=. benchmarks/paper_figures/verify_rows.jl paper_benchmarks_lambda1.csv out_l1.csv 0 1 1
#
# The last argument is 1 for the lambda = 1 set (stiffness_ratio = 1) and 0 for the paper set.
# The output has a `match` column per row.
using SoftPack
input, output = ARGS[1], ARGS[2]
shard, nshard = parse(Int, ARGS[3]), parse(Int, ARGS[4])
lambda1 = ARGS[5] == "1"
# Julia indexes from 1. Columns: 1 benchmark, 2 dimension, 3 contact, 4 mu, 5 N, 6 seed, 7 P,
# 8 phi, 9 z, 10 rattlers, 11 steps, 12 converged, 13 seconds
lines = readlines(input)
rows = [split(l, ',') for l in lines[2:end] if !isempty(strip(l))]
open(output, "w") do io
    println(io, "set,row,benchmark,dimension,contact,mu,N,seed,P,phi,z,rattlers,steps,converged,seconds,phi_new,z_new,rattlers_new,steps_new,converged_new,seconds_new,match")
end
for (idx, r) in enumerate(rows)
    (idx - 1) % nshard == shard || continue
    benchmark = r[1]; dim = parse(Int, r[2]); contact_s = r[3]; mu_s = r[4]
    N = parse(Int, r[5]); seed = parse(Int, r[6]); P = parse(Float64, r[7])
    kw = Dict{Symbol,Any}(:dimension => dim, :particles_count => N, :seed => seed, :target => Pressure(P))
    kw[:contact] = contact_s == "Hookean" ? Hookean() : Hertzian()
    # the lambda = 1 driver makes every 3D run monodisperse; the paper driver only the silbert rows
    if dim == 3 && (lambda1 || benchmark == "silbert")
        kw[:particles_size_distribution] = Monodisperse()
    end
    if mu_s != "none"
        mu = parse(Float64, mu_s)
        kw[:friction] = lambda1 ? CundallStrack(friction_coefficient = mu, stiffness_ratio = 1.0) :
                                  CundallStrack(friction_coefficient = mu)
    end
    t0 = time()
    p = pack(; kw...)
    elapsed = round(time() - t0, digits = 2)
    phi_new = p.packing_fraction; z_new = p.contact_number; rat_new = count(p.rattlers)
    steps_new = p.steps; conv_new = p.converged
    phi_old = parse(Float64, r[8]); z_old = parse(Float64, r[9]); rat_old = parse(Int, r[10])
    steps_old = parse(Int, r[11]); conv_old = r[12] == "true"
    match = phi_new == phi_old && z_new == z_old && rat_new == rat_old &&
            steps_new == steps_old && conv_new == conv_old
    fields = vcat([lambda1 ? "lambda1" : "paper", string(idx)], r[1:13],
                  [string(phi_new), string(z_new), string(rat_new), string(steps_new),
                   string(conv_new), string(elapsed), string(match)])
    open(output, "a") do io
        println(io, join(fields, ","))
        flush(io)
    end
end
println("shard $shard done")
