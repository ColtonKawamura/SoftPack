# Linear-response check of every packing pack() makes, against the shear test of
# Dagois-Bohy, Tighe, Simon, Henkes and van Hecke, PRL 109, 095703 (2012): a
# compression-only (CO) packing can sit at a minimum of the energy with respect
# to the particle positions yet be unstable to shear, with G < 0 along some
# directions, while its pressure and bulk modulus stay positive.
#
# Usage: julia --project=. benchmarks/shear_modulus.jl [grid|paper|all|selftest]
#
#   grid      the 2470 packing attempts of benchmarks/factorial.jl, with this
#             check attached to every one through its OBSERVER hook
#   paper     the paper's own 2D grid: N = 16..1024, P = 1e-6..1e-2, seeds
#   all       grid, then paper
#   selftest  the analytic Hessian against the force model of the code itself
#             (run this once before trusting a sweep)
#
# One row per packing, appended as soon as the row ends:
#   block,id,name,status,detail,pack_s,check_s,D,N,rattlers,P,z,dz,ndz,dof,lam,gmin,gmax,gdc,type
#
#   type  I   G > 0 in every shear direction (truly jammed in the paper's sense)
#         II  G < 0 in every shear direction
#         III G changes sign with direction (improperly jammed)
#         na  Walls boundary: the box shape is not a degree of freedom of pack(),
#             so the shear test does not apply and only z is recorded
#   dz    z - z_iso with z_iso = 4 - 4/N in 2D and 6 - 6/N in 3D (periodic)
#   ndz   N dz, the paper's excess number of contacts
#   lam   smallest eigenvalue of the extended Hessian, translations projected out
#   gmin, gmax, gdc   smallest and largest G over all shear directions, and the
#             average over directions (the trace of the strain block per direction)
#
# Method. The extended Hessian K of the paper's Supplemental Material is
# assembled at the packing: q = (u, e) with u the particle displacements (plus
# spins when friction carries them) and e the two (2D) or five (3D) independent
# traceless symmetric strains of the box. The shear modulus along a unit strain
# direction e is
#
#   G(e) = e^T K_red e / V,   K_red = K_ss - K_us^T K_uu^-1 K_us,
#
# the Schur complement over the particle degrees of freedom: the affine answer
# minus the non-affine relaxation. Translations are projected out of K_uu. The
# smallest eigenvalue of the full extended matrix is lam, and G is positive
# definite in every direction exactly when lam > 0 (Supplemental Material).
# In 2D the strain directions e(theta) cover the whole unit circle of strain
# space and in 3D all unit strain tensors; the extremal G are therefore the
# eigenvalues of K_red, not sampled angles.
#
# Normal contact blocks carry k_n n n^T and the prestress term
# (f_n / r)(I - n n^T), the exact second derivative of the soft-sphere energy;
# selftest checks the assembled K against finite differences of the forces in
# src/contacts.jl. Tangential blocks carry k_t J^T J with the lever arms of the
# contact table, their strain coupling included; a sliding contact contributes
# no tangential stiffness, and the tangential prestress terms
# O(tangential force / radius) are left out (they vanish at low pressure, and
# the paper's frictionless rows do not have them at all).

using SoftPack, LinearAlgebra, Printf, Logging, StaticArrays

const HERE = @__DIR__
const SHEAR_OUT = get(ENV, "SHEAR_CSV", joinpath(HERE, "shear_modulus.csv"))
const SHEAR_HEADER = "block,id,name,status,detail,pack_s,check_s,D,N,rattlers,P,phi,z,dz,ndz,dof,lam,gmin,gmax,gdc,contact,friction,boundary,type"

# The CSV is rewritten at the start of every invocation (see shearmain): a rerun
# must not append a second copy of the grid to a stale file.

clean(s) = replace(replace(string(s), "," => ";"), "\n" => " ")

law_name(p) = p === nothing ? "-" : string(nameof(typeof(p.settings.contact)))
friction_name(p) = p === nothing || p.settings.friction === nothing ? "none" :
                   string(nameof(typeof(p.settings.friction)))
boundary_name(p) = p === nothing ? "-" : string(nameof(typeof(p.settings.boundary)))

function write_shear_row(block, id, name, status, detail, pack_seconds, check_seconds,
                         p, r)
    pack_field = pack_seconds === nothing ? "" : @sprintf("%.2f", pack_seconds)
    check_field = @sprintf("%.2f", check_seconds)
    fields = if r === nothing
        vcat([clean(block), string(id), clean(name), clean(status), clean(detail),
              pack_field, check_field], fill("", 17))
    else
        [clean(block), string(id), clean(name), clean(status), clean(detail),
         pack_field, check_field,
         string(r.D), string(r.N), string(r.rattlers), @sprintf("%.6g", r.P),
         @sprintf("%.6g", p.packing_fraction), @sprintf("%.6g", r.z),
         @sprintf("%.6g", r.dz), @sprintf("%.6g", r.ndz),
         string(r.dof), @sprintf("%.6g", r.lam), @sprintf("%.6g", r.gmin),
         @sprintf("%.6g", r.gmax), @sprintf("%.6g", r.gdc),
         law_name(p), friction_name(p), boundary_name(p), r.type]
    end
    open(io -> println(io, join(fields, ",")), SHEAR_OUT, "a")
    return nothing
end

# The grid is the one benchmark/factorial.jl defines: include it (it stays quiet
# unless it is the program) and point its own CSV at a scratch file. Its
# OBSERVER hook then runs this check on every attempt that returns a packing.
ENV["FACTORIAL_CSV"] = get(ENV, "FACTORIAL_CSV", joinpath(mktempdir(), "factorial.csv"))
include(joinpath(HERE, "factorial.jl"))

# --- the strain basis ------------------------------------------------------

"Orthonormal basis of the traceless symmetric strain tensors."
function strain_basis(D::Int)
    if D == 2
        return Matrix{Float64}[[1.0 0.0; 0.0 -1.0] / sqrt(2), [0.0 1.0; 1.0 0.0] / sqrt(2)]
    end
    return Matrix{Float64}[[1 0 0.0; 0 -1.0 0; 0 0 0.0] / sqrt(2),
                           [1 0 0.0; 0 1.0 0; 0 0 -2.0] / sqrt(6),
                           [0 1.0 0; 1.0 0 0; 0 0 0.0] / sqrt(2),
                           [0 0 1.0; 0 0 0.0; 1.0 0 0] / sqrt(2),
                           [0 0 0.0; 0 0 1.0; 0 1.0 0] / sqrt(2)]
end

"Skew matrix of a 3-vector, so that a x b = cross_matrix(a) * b."
function cross_matrix(a)
    return [0 -a[3] a[2]; a[3] 0 -a[1]; -a[2] a[1] 0]
end

# --- the check -------------------------------------------------------------

struct ShearResult
    D::Int
    N::Int
    rattlers::Int
    P::Float64
    z::Float64
    dz::Float64
    ndz::Float64
    dof::Int
    lam::Float64
    gmin::Float64
    gmax::Float64
    gdc::Float64
    type::String
end

"""
    hessian_blocks(p; rotations = :sticking, drop_rattlers = true,
                   sliding = :from_table)

The contact-table assembly of the stiffness matrix of the packing `p`: `K0` is
the particle block, `C` the coupling to the `Ks` strain block, `nact` the number
of particles kept and `nd` the number of rows. `rotations` says which spins carry
stiffness: `:sticking` only the particles with a non-sliding tangential contact
(a free spin is not a degree of freedom of the energy), or `:all` for a check
against the finite-difference Hessian. `drop_rattlers = false` keeps every
particle, which the selftest needs to compare with the code's own forces.
`sliding = :none` treats every tangential contact as sticking, which the selftest
needs because it evaluates the model at zero tangential stretch.
"""
function hessian_blocks(p; rotations::Symbol = :sticking, drop_rattlers::Bool = true,
                        sliding::Symbol = :from_table)
    act = drop_rattlers ? .!p.rattlers : trues(length(p.diameters))
    return hessian_blocks_table(p.contacts, p.settings.dimension, length(p.diameters), act;
                                rotations = rotations, sliding = sliding)
end

"""
    hessian_blocks_table(t, D, N, act; rotations, sliding)

The assembly itself, from one `ContactTable` (`act` marks the particles that are
kept). `hessian_blocks` wraps it for a `Packing`; the selftest also calls it on
a hand-built `System`.
"""
function hessian_blocks_table(t, D::Int, N::Int, act;
                              rotations::Symbol = :sticking, sliding::Symbol = :from_table)
    # a contact that touches a rattler carries no load: it goes with the rattler
    pairs = [c for c in eachindex(t.first)
             if t.wall_id[c] == 0 && act[t.first[c]] && act[t.second[c]]]
    nact = count(act)
    R = D == 2 ? 1 : 3
    roti = zeros(Int, N)
    if rotations === :all
        nact > 0 && (roti[findall(act)] .= 1:nact)
        nrot = nact
    else
        sticking = falses(N)
        for c in pairs
            if t.tangential_stiffnesses[c] > 0 && !t.sliding[c]
                sticking[t.first[c]] = true
                sticking[t.second[c]] = true
            end
        end
        nrot = count(sticking)
        nrot > 0 && (roti[findall(sticking)] .= 1:nrot)
    end
    mapi = zeros(Int, N)
    nact > 0 && (mapi[findall(act)] .= 1:nact)
    nd = D * nact + R * nrot
    K0 = zeros(nd, nd)
    B = strain_basis(D)
    ns = length(B)
    C = zeros(nd, ns)
    Ks = zeros(ns, ns)
    I_D = Matrix{Float64}(I, D, D)
    for c in pairs
        i, j = t.first[c], t.second[c]
        nv = t.normals[c]
        b = t.branches[c]
        r = norm(b)
        kn = t.normal_stiffnesses[c]
        fn = t.normal_forces[c]
        kt = t.tangential_stiffnesses[c]
        Hc = kn * (nv * nv') - (fn / r) * (I_D - nv * nv')
        ii = (D * (mapi[i] - 1) + 1):(D * mapi[i])
        jj = (D * (mapi[j] - 1) + 1):(D * mapi[j])
        K0[ii, ii] .+= Hc
        K0[jj, jj] .+= Hc
        K0[ii, jj] .-= Hc
        K0[jj, ii] .-= Hc
        for a in 1:ns
            vb = Hc * (B[a] * b)
            C[ii, a] .+= vb
            C[jj, a] .-= vb
            for a2 in 1:ns
                Ks[a, a2] += (B[a] * b)' * (Hc * (B[a2] * b))
            end
        end
        # tangential springs: k_t J^T J, J = Pt * du_contact/dq_local, with the
        # strain coupling through the affine contact-point displacement Pt (e b)
        sticks = kt > 0 && (sliding === :none || !t.sliding[c])
        if sticks
            nloc = 2 * D + 2 * R
            Ju = zeros(D, nloc)
            Ju[:, 1:D] .= I_D
            Ju[:, (D + 1):(2D)] .= -I_D
            # the code's own convention (src/contacts.jl): the contact point sits
            # at -R_i n from the center of i and at +R_j n from the center of j
            ri = -t.levers_first[c] * nv           # center of i to the contact
            rj = t.levers_second[c] * nv           # center of j to the contact
            if D == 2
                Ju[:, 2D + 1] .= (-ri[2], ri[1])   # z cross r_i
                Ju[:, 2D + 2] .= (rj[2], -rj[1])   # minus z cross r_j
            else
                Ju[:, (2D + 1):(2D + 3)] .= -cross_matrix(ri)
                Ju[:, (2D + 4):(2D + 6)] .= cross_matrix(rj)
            end
            Pt = I_D - nv * nv'
            J = Pt * Ju
            Kt = kt * (J' * J)
            loc = Int[]
            append!(loc, ii)
            append!(loc, jj)
            if D == 2
                push!(loc, roti[i] > 0 ? D * nact + roti[i] : 0)
                push!(loc, roti[j] > 0 ? D * nact + roti[j] : 0)
            else
                for d in 0:2
                    push!(loc, roti[i] > 0 ? D * nact + 3 * (roti[i] - 1) + d + 1 : 0)
                end
                for d in 0:2
                    push!(loc, roti[j] > 0 ? D * nact + 3 * (roti[j] - 1) + d + 1 : 0)
                end
            end
            for a in 1:nloc, b2 in 1:nloc
                (loc[a] == 0 || loc[b2] == 0) && continue
                K0[loc[a], loc[b2]] += Kt[a, b2]
            end
            for a in 1:ns
                s_loc = zeros(nloc)
                s_loc[1:D] .= B[a] * b
                gvec = J * s_loc
                cvec = kt * (J' * gvec)
                for p_i in 1:nloc
                    loc[p_i] == 0 && continue
                    C[loc[p_i], a] += cvec[p_i]
                end
                for a2 in 1:ns
                    s2 = zeros(nloc)
                    s2[1:D] .= B[a2] * b
                    Ks[a, a2] += kt * (gvec)' * (J * s2)
                end
            end
        end
    end
    return K0, C, Ks, nact, nd
end

"""
    shear_check(p) -> ShearResult

The paper's linear-response test at the packing `p`: the extended Hessian, its
smallest eigenvalue and the extremes of G over every shear direction.
"""
function shear_check(p)
    D = p.settings.dimension
    N = length(p.diameters)
    P = p.pressure
    z = p.contact_number
    nr = count(.!p.rattlers)
    ziso = D == 2 ? 4 - 4 / max(nr, 1) : 6 - 6 / max(nr, 1)
    dz = z - ziso
    ndz = nr * dz
    if !(p.settings.boundary isa Periodic) || nr < D + 1
        return ShearResult(D, N, sum(p.rattlers), P, z, dz, ndz, 0,
                           NaN, NaN, NaN, NaN, "na")
    end
    K0, C, Ks, nact, nd = hessian_blocks(p)
    nd <= D && return ShearResult(D, N, sum(p.rattlers), P, z, dz, ndz, 0,
                                  NaN, NaN, NaN, NaN, "na")
    T = zeros(nd, D)
    for d in 1:D, n in 1:nact
        T[D * (n - 1) + d, d] = 1.0
    end
    Q = qr(T).Q[:, (D + 1):nd]
    K0r = Q' * K0 * Q
    Cr = Q' * C
    Kfull = [K0r Cr; Cr' Ks]
    lam = eigmin(Symmetric(Kfull))
    Kred = Ks - Cr' * (pinv(Symmetric(K0r)) * Cr)
    V = p.box_side^D
    ge = eigvals(Symmetric(Kred)) ./ V
    gmin, gmax = minimum(ge), maximum(ge)
    gdc = sum(ge) / length(ge)
    typ = gmin > 0 ? "I" : (gmax < 0 ? "II" : "III")
    return ShearResult(D, N, sum(p.rattlers), P, z, dz, ndz, nd - D,
                       lam, gmin, gmax, gdc, typ)
end

# --- selftest: the analytic blocks against the code's own forces -----------

"""
    numeric_K0(system; h = 1e-6, zero_stretch = false) -> Matrix

Finite-difference Hessian of the elastic forces and torques of a `System` over
all particle displacements and spins, from the code's own force model.
Each perturbation starts from a fresh copy of the system with the spring state
of the packing, so the difference is the linear response at that state. Used
only by selftest.
"""
function numeric_K0(system; h = 1e-6, zero_stretch::Bool = false)
    s0 = system
    D = length(s0.positions[1])
    np = length(s0.positions)
    R = D == 2 ? 1 : 3
    nd = (D + R) * np
    base_pos = copy(s0.positions)
    base_rot = copy(s0.rotations)
    function response(pos, rot)
        s = deepcopy(s0)
        s.positions .= pos
        s.rotations .= rot
        s.last_positions .= base_pos
        s.last_rotations .= base_rot
        if zero_stretch
            # clear the stored tangential stretch: the force model is then the
            # conservative spring model the analytic blocks describe (the
            # projection of an old stretch onto the turning contact plane is a
            # non-conservative detail of src/contacts.jl, not a potential term)
            for q in eachindex(s.neighbors.tangential)
                s.neighbors.tangential[q] = zero(s.neighbors.tangential[q])
            end
            s.neighbors.sliding .= false
        end
        SoftPack.evaluate_forces!(s)
        return vcat([s.forces[i][d] for i in 1:np for d in 1:D],
                    [s.torques[i][d] for i in 1:np for d in 1:R])
    end
    K = zeros(nd, nd)
    for m in 1:nd
        pos = copy(base_pos)
        rot = copy(base_rot)
        if m <= D * np
            i = (m - 1) ÷ D + 1
            d = (m - 1) % D + 1
            pos[i] = Base.setindex(pos[i], pos[i][d] + h, d)
            fp = response(pos, rot)
            pos[i] = Base.setindex(pos[i], pos[i][d] - 2h, d)
            fm = response(pos, rot)
        else
            m2 = m - D * np
            i = (m2 - 1) ÷ R + 1
            d = (m2 - 1) % R + 1
            rot[i] = Base.setindex(rot[i], rot[i][d] + h, d)
            fp = response(pos, rot)
            rot[i] = Base.setindex(rot[i], rot[i][d] - 2h, d)
            fm = response(pos, rot)
        end
        K[:, m] = -(fp .- fm) ./ (2h)
    end
    return K
end

"""
    numeric_blocks(system; h = 1e-6) -> (K0, C, Ks)

Finite differences of the code's own forces and energy for a hand-built `System`:
`K0` from forces under particle displacements and spins, `C` from forces under an
affine strain `r_i -> (I + h E_a) r_i` at fixed particles, `Ks` from the energy
under two strains. The lattices the selftest uses sit in a box much larger than
the strain step, so no contact crosses a periodic image. Used only by selftest.
"""
function numeric_blocks(system; h = 1e-6)
    s0 = system
    D = length(s0.positions[1])
    np = length(s0.positions)
    R = D == 2 ? 1 : 3
    nd = (D + R) * np
    B = strain_basis(D)
    ns = length(B)
    base = copy(s0.positions)
    function evaluate(pos, rot = s0.rotations)
        s = deepcopy(s0)
        s.positions .= pos
        s.last_positions .= base          # the perturbation is the spring advance
        s.rotations .= rot
        s.last_rotations .= s0.rotations
        SoftPack.evaluate_forces!(s)
        f = vcat([s.forces[i][d] for i in 1:np for d in 1:D],
                 [s.torques[i][d] for i in 1:np for d in 1:R])
        return f, s.energy
    end
    function strain_pos(factors)
        M = Matrix{Float64}(I, D, D)
        for (a, γ) in factors
            M += γ * B[a]
        end
        return [SVector{D,Float64}(M * collect(r)) for r in base]
    end
    K0 = zeros(nd, nd)
    for m in 1:nd
        pos = copy(base)
        if m <= D * np
            i = (m - 1) ÷ D + 1
            d = (m - 1) % D + 1
            pos[i] = Base.setindex(pos[i], pos[i][d] + h, d)
            fp, _ = evaluate(pos)
            pos[i] = Base.setindex(pos[i], pos[i][d] - 2h, d)
            fm, _ = evaluate(pos)
        else
            m2 = m - D * np
            i = (m2 - 1) ÷ R + 1
            d = (m2 - 1) % R + 1
            rot = copy(s0.rotations)
            rot[i] = Base.setindex(rot[i], rot[i][d] + h, d)
            fp, _ = evaluate(pos, rot)
            rot[i] = Base.setindex(rot[i], rot[i][d] - 2h, d)
            fm, _ = evaluate(pos, rot)
        end
        K0[:, m] = -(fp .- fm) ./ (2h)
    end
    C = zeros(nd, ns)
    for a in 1:ns
        fp, _ = evaluate(strain_pos([(a, h)]))
        fm, _ = evaluate(strain_pos([(a, -h)]))
        C[:, a] = -(fp .- fm) ./ (2h)
    end
    # Ks[a, b] = d2U/dgamma_a dgamma_b = g_a' C[:, b], with g_a the affine displacement
    # of every particle under strain a (exact: that map is linear in gamma). The energy
    # cannot serve here: SoftPack's energy holds the normal contact term only, not the
    # tangential spring energy, which the forces do carry.
    ggen = zeros(nd, ns)
    for a in 1:ns, i in 1:np
        gi = B[a] * collect(base[i])
        for d in 1:D
            ggen[D * (i - 1) + d, a] = gi[d]
        end
    end
    Ks = ggen' * C
    return K0, C, Ks
end

function selftest()
    Logging.disable_logging(Logging.Warn)
    cases = [("2D Hookean", (dimension = 2, particles_count = 32,
                            target = Pressure(1e-2), seed = 1)),
             ("3D Hookean", (dimension = 3, particles_count = 64,
                            target = Pressure(1e-2), seed = 1)),
             ("2D Hertzian CundallStrack", (dimension = 2, particles_count = 32,
                                            contact = Hertzian(),
                                            friction = CundallStrack(friction_coefficient = 0.5),
                                            target = Pressure(1e-2), seed = 1))]
    failures = 0
    for (name, options) in cases
        p = pack(; options...)
        case_failures = 0
        D = p.settings.dimension
        R = D == 2 ? 1 : 3
        np = length(p.diameters)
        frictional = any(>(0), p.contacts.tangential_stiffnesses)
        # with the stored stretch cleared nothing sits at the Coulomb cap, so the
        # analytic blocks must treat every tangential contact as sticking
        K0, _, _, nact, nd = hessian_blocks(p; rotations = :all, drop_rattlers = false,
                                            sliding = :none)
        Kn = numeric_K0(p.system; zero_stretch = frictional)
        scale = maximum(abs, Kn)
        gap = maximum(abs, K0 - Kn) / scale
        println(@sprintf("%-28s dof %d, relative gap %.3g", name, nd, gap))
        if gap > 1e-6
            println("    FAIL: analytic K and the finite-difference K disagree")
            case_failures += 1
        end
        # a uniform translation is a zero-energy direction of the exact Hessian;
        # the ordering is [every particle's displacement, then every spin]
        vec = zeros((D + R) * np)
        for i in 1:np, d in 1:D
            vec[D * (i - 1) + d] = 1.0
        end
        nullity = norm(Kn * vec) / (norm(vec) * scale)
        println(@sprintf("%-28s translation null vector residual %.3g", "", nullity))
        if nullity > 1e-6
            println("    FAIL: a translation is not a null vector")
            case_failures += 1
        end
        r = shear_check(p)
        println(@sprintf("%-28s type %s, lam %.3g, gmin %.3g, gmax %.3g",
                         "", r.type, r.lam, r.gmin, r.gmax))
        if !(r.type in ("I", "II", "III")) || !isfinite(r.lam)
            println("    FAIL: the check returned no verdict")
            case_failures += 1
        end
        failures += case_failures
    end
    # 3D Mindlin on a hand-built lattice: no near-touching contacts (a packing
    # always has some, where the Coulomb cap sits below k_t times the finite
    # difference step and the difference state caps a contact the potential does
    # not), so the 3D tangential algebra (spin cross products) is checked cleanly
    dofs = 3
    spacing = 0.98
    positions = SVector{3,Float64}[]
    for x in 0:1, y in 0:1, z in 0:1
        push!(positions, SVector(x * spacing, y * spacing, z * spacing))
    end
    lattice = SoftPack.System(positions, ones(8), ones(8), 4.0, Hertzian(),
                              Mindlin(friction_coefficient = 0.5), Periodic())
    lattice.last_positions .= lattice.positions
    SoftPack.evaluate_forces!(lattice)
    K0, Ca, Ksa, nact, nd = hessian_blocks_table(lattice.table, 3, 8, trues(8);
                                                 rotations = :all, sliding = :none)
    Kn = numeric_K0(lattice; zero_stretch = true)
    K0n, Cn, Ksn = numeric_blocks(lattice)
    scale = maximum(abs, Kn)
    gap = maximum(abs, K0 - Kn) / scale
    gcp = maximum(abs, Ca - Cn) / maximum(abs, Cn)
    gsp = maximum(abs, Ksa - Ksn) / maximum(abs, Ksn)
    println(@sprintf("%-28s dof %d, K0 gap %.3g, C gap %.3g, Ks gap %.3g",
                     "3D Mindlin lattice", nd, gap, gcp, gsp))
    if !(gap < 1e-6 && gcp < 1e-6 && gsp < 1e-6)
        println("    FAIL: the analytic blocks and the finite differences disagree")
        failures += 1
    end
    # 2D Hookean lattice: the strain couplings C and Ks, which set every G, against
    # finite differences of the code's own forces (C) and energy (Ks)
    positions2 = SVector{2,Float64}[]
    for x in 0:1, y in 0:1
        push!(positions2, SVector(x * spacing, y * spacing))
    end
    lattice2 = SoftPack.System(positions2, ones(4), ones(4), 4.0, Hookean(), nothing,
                               Periodic())
    lattice2.last_positions .= lattice2.positions
    SoftPack.evaluate_forces!(lattice2)
    _, Ca, Ksa, _, _ = hessian_blocks_table(lattice2.table, 2, 4, trues(4);
                                            rotations = :all, sliding = :none)
    _, Cn, Ksn = numeric_blocks(lattice2)
    gc = maximum(abs, Ca - Cn) / maximum(abs, Cn)
    gs = maximum(abs, Ksa - Ksn) / maximum(abs, Ksn)
    println(@sprintf("%-28s strain blocks: C gap %.3g, Ks gap %.3g",
                     "2D Hookean lattice", gc, gs))
    if !(gc < 1e-6 && gs < 1e-6)
        println("    FAIL: the strain blocks and the finite differences disagree")
        failures += 1
    end
    # The production configuration (:sticking, :from_table, rattlers dropped) must
    # reproduce the fully checked one wherever nothing slides and no rattler is present
    pp = pack(dimension = 2, particles_count = 32, contact = Hertzian(),
              friction = CundallStrack(friction_coefficient = 0.5),
              target = Pressure(1e-2), seed = 1)
    prod_checked = sum(pp.rattlers) == 0 && !any(pp.contacts.sliding)
    if prod_checked
        Kp, Cp, Ksp, _, _ = hessian_blocks(pp)
        Kq, Cq, Ksq, _, _ = hessian_blocks(pp; rotations = :all, drop_rattlers = false,
                                           sliding = :none)
        scale_d = maximum(abs, Kq)
        prod = max(max(maximum(abs, Kp - Kq), maximum(abs, Cp - Cq)),
                   maximum(abs, Ksp - Ksq)) / scale_d
        println(@sprintf("%-28s production path vs checked path: %.3g",
                         "2D Hertzian CundallStrack", prod))
        if prod > 1e-12
            println("    FAIL: the production options differ from the checked ones")
            failures += 1
        end
    else
        println("    note: production-path check skipped (sliding contacts or rattlers)")
    end
    verdict = failures == 0 ?
        (prod_checked ? "selftest: PASS" : "selftest: PASS (production path skipped)") :
        "selftest: FAIL ($failures checks)"
    println(verdict)
    return failures == 0 ? 0 : 1
end

# --- the paper's own grid --------------------------------------------------

function block_paper()
    println("== paper: 2D periodic Hookean frictionless bidisperse, N x P x seeds ==")
    seeds = Dict(16 => 20, 32 => 20, 64 => 20, 128 => 20, 256 => 10, 512 => 8, 1024 => 5)
    id = 0
    for N in (16, 32, 64, 128, 256, 512, 1024), Pt in (1e-6, 1e-5, 1e-4, 1e-3, 1e-2),
        s in 1:seeds[N]
        id += 1
        name = "paper|N=$N|P=$Pt|seed=$s"
        t = time()
        p = nothing
        status, detail = "ok", ""
        try
            p = pack(dimension = 2, particles_count = N, target = Pressure(Pt),
                     seed = s, steps_max = 200_000)
            p.converged || (status = "nonconverged")
        catch e
            status = "error"
            detail = sprint(showerror, e)[1:min(end, 160)]
        end
        pack_seconds = time() - t
        tc = time()
        r = p === nothing ? nothing : shear_check(p)
        write_shear_row("paper", id, name, status, detail, pack_seconds, time() - tc, p, r)
        id % 25 == 0 && (println("  ... ", id, " paper packings"); flush(stdout))
    end
end

# --- the factorial grid, through its observer ------------------------------

function grid_observer(block, id, name, status, p, pack_seconds)
    tc = time()
    r = p === nothing ? nothing : shear_check(p)
    write_shear_row(block, id, name, status, "", pack_seconds, time() - tc, p, r)
    return nothing
end

function block_grid()
    println("== grid: every packing-producing attempt of factorial.jl ==")
    OBSERVER[] = grid_observer
    main(["all"])
    return nothing
end

# --- entry -----------------------------------------------------------------

function shearmain(args)
    requested = isempty(args) ? ["all"] : args
    for name in requested
        name in ("selftest", "paper", "grid", "all") ||
            error("unknown block $name; choose from grid, paper, all, selftest")
    end
    # one CSV per invocation, never an append to a stale one; selftest touches no CSV
    if any(name -> name in ("paper", "grid", "all"), requested)
        open(io -> println(io, SHEAR_HEADER), SHEAR_OUT, "w")
    end
    for name in requested
        if name == "selftest"
            selftest()
        elseif name == "paper"
            block_paper()
        elseif name == "grid"
            block_grid()
        else # "all"
            block_grid()
            block_paper()
        end
    end
    return 0
end

if abspath(PROGRAM_FILE) == abspath(@__FILE__)
    exit(shearmain(ARGS))
end
