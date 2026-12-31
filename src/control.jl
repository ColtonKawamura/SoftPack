# ---------------------------------------------------------------------------
#  Run control: the compression state a restart needs (design §2, §6), the
#  absolute step counter, and the recording schedules for restart files,
#  snapshots and the movie (design §6, §11).
# ---------------------------------------------------------------------------

"""
    CompressionState{Dimension}

What the compression protocol must remember between trials (design §2): the accepted
positions and side, the strain step, the counts of accepted and rejected steps, whether
drag is on, and the state the trial in progress started from, which a restart repeats.
"""
mutable struct CompressionState{Dimension}
    positions_accepted::Vector{SVector{Dimension,Float64}}
    length_box_side_accepted::Float64
    strain_step::Float64
    compressions_number_accepted::Int
    compressions_number_rejected::Int
    is_drag_on::Bool
    index_step_trial_start::Int
    is_mid_trial::Bool
    rotations_trial_start::Union{Nothing,Any}
    positions_trial_start::Union{Nothing,Any}
    length_box_side_trial_start::Float64
    neighbors_list_trial_start::Union{Nothing,Any}
    walls_trial_start::Union{Nothing,Any}
    is_trial_resumed::Bool
end

CompressionState(positions::Vector{SVector{Dimension,Float64}}, length_box_side::Float64,
                 strain_step::Float64) where {Dimension} =
    CompressionState{Dimension}(copy(positions), length_box_side, strain_step, 0, 0, false,
                                0, false, nothing, nothing, 0.0, nothing, nothing, false)

"""
    RecordingSchedule

One recording schedule: an interval of steps or wall-clock time, and the step and clock
time of the next recording.
"""
mutable struct RecordingSchedule
    every::RecordingInterval
    index_step_next::Int
    time_next::Float64
    time_started::Float64
end

RecordingSchedule(every::Integer, time_started::Float64, index_step::Int = 0) =
    RecordingSchedule(every, index_step + Int(every), Inf, time_started)
RecordingSchedule(every::Period, time_started::Float64, index_step::Int = 0) =
    RecordingSchedule(every, typemax(Int),
                      time_started + Dates.Millisecond(every).value / 1000, time_started)

"""
    is_recording_due(schedule, index_step) -> Bool

True when a recording is due at this step (or, for a wall-clock interval, now).
"""
function is_recording_due(schedule::RecordingSchedule, index_step::Int)
    if schedule.every isa Integer
        return index_step >= schedule.index_step_next
    end
    return time() >= schedule.time_next
end

"""
    advance_schedule!(schedule, index_step)

Move the schedule to its next recording.
"""
function advance_schedule!(schedule::RecordingSchedule, index_step::Int)
    if schedule.every isa Integer
        schedule.index_step_next = index_step + Int(schedule.every)
    else
        schedule.time_next = time() + Dates.Millisecond(schedule.every).value / 1000
    end
    return schedule
end

# ---------------------------------------------------------------------------
#  The run's diagnostics: every `steps_number_between_samples` steps, one sample of what the
#  figures and a reader want to see — the step, the pressure, the packing fraction, the
#  force residual and the mean kinetic energy. Recording reads the system and never changes
#  the trajectory; the buffer is held to `samples_number_max` samples by keeping every other
#  one and doubling the interval, so a long run costs the same memory as a short one (design
#  §11).
# ---------------------------------------------------------------------------

"""
One sample series of a run: `indices_step`, `pressures`, `fractions_packing`,
`forces_residual`, `accelerations_max` and `energies_kinetic_mean`.
"""
mutable struct RunTrace
    steps_number_between_samples::Int
    samples_number_max::Int
    indices_step::Vector{Int}
    pressures::Vector{Float64}
    fractions_packing::Vector{Float64}
    forces_residual::Vector{Float64}
    accelerations_max::Vector{Float64}
    energies_kinetic_mean::Vector{Float64}
end

RunTrace(; steps_number_between_samples::Int = 20, samples_number_max::Int = 4_000) =
    RunTrace(steps_number_between_samples, samples_number_max, Int[], Float64[], Float64[],
             Float64[], Float64[], Float64[])

Base.length(trace::RunTrace) = length(trace.indices_step)
Base.isempty(trace::RunTrace) = isempty(trace.indices_step)

"""The mean kinetic energy per particle of the live system, translation and rotation."""
function compute_energy_kinetic_mean_trace(
    system::ParticleSystem{Dimension}) where {Dimension}
    energy_total = 0.0
    @inbounds for index_particle in eachindex(system.positions)
        energy_total += 0.5 * system.masses[index_particle] *
                        dot_in_order(system.velocities[index_particle],
                                     system.velocities[index_particle])
        energy_total += 0.5 * system.moments_inertia[index_particle] *
                        dot_in_order(system.spins[index_particle],
                                     system.spins[index_particle])
    end
    return energy_total / length(system.positions)
end

"""
    RunControl{Dimension}

Everything a step needs besides the `ParticleSystem`: the settings, the compression state,
the absolute step count against `steps_number_max`, and the recording schedules with their
collected frames.
"""
mutable struct RunControl{Dimension}
    parameters::PackParameters
    compression_state::CompressionState{Dimension}
    index_step::Int
    index_step_at_start::Int
    steps_number_max::Int
    timestep::Float64
    restart_schedule::Union{Nothing,RecordingSchedule}
    snapshot_schedule::Union{Nothing,RecordingSchedule}
    movie_schedule::Union{Nothing,RecordingSchedule}
    snapshot_frames::Vector{Matrix{Float64}}
    movie_frames_directory::Union{Nothing,String}
    movie_frames_number::Int
    movie_size_pixels::Int
    movie_frames_per_second::Int
    movie_shading::Symbol
    movie_particles_color::Symbol
    movie_path::String
    is_movie_command_ok::Bool
    warnings::Vector{String}
    trace::RunTrace
end

function RunControl(positions::Vector{SVector{Dimension,Float64}}, length_box_side::Float64,
                    parameters::PackParameters; index_step::Int = 0,
                    timestep::Float64 = 0.0) where {Dimension}
    time_started = time()
    strain_step =
        parameters.protocol isa IsotropicCompression ? parameters.protocol.strain_step : 0.0
    restart_schedule = parameters.restart_file isa RestartFile ?
        RecordingSchedule(parameters.restart_file.every, time_started, index_step) : nothing
    snapshot_schedule = parameters.snapshots isa Snapshots ?
        RecordingSchedule(parameters.snapshots.every, time_started, index_step) : nothing
    movie_schedule = parameters.movie isa Movie ?
                     RecordingSchedule(parameters.movie.every, time_started, index_step) :
                     nothing
    movie_frames_directory =
        parameters.movie isa Movie ? mktempdir(; prefix = "softpack-movie-") : nothing
    movie_path = parameters.movie isa Movie ? parameters.movie.path : ""
    movie_size_pixels = parameters.movie isa Movie ? parameters.movie.size_pixels : 640
    movie_frames_per_second =
        parameters.movie isa Movie ? parameters.movie.frames_per_second : 25
    movie_shading = parameters.movie isa Movie ? parameters.movie.shading : :ball
    movie_particles_color = parameters.movie isa Movie ? parameters.movie.particles_color :
                            :auto
    return RunControl{Dimension}(
        parameters, CompressionState(positions, length_box_side, strain_step), index_step,
        index_step, parameters.steps_number_max, timestep, restart_schedule,
        snapshot_schedule, movie_schedule, Matrix{Float64}[], movie_frames_directory, 0,
        movie_size_pixels, movie_frames_per_second, movie_shading, movie_particles_color,
        movie_path, true, String[], RunTrace())
end

"""
The largest reduced acceleration of the live system, `max_i |F_i| / m_i` (the Leiden test's
quantity).
"""
function find_acceleration_max(system::ParticleSystem{Dimension}) where {Dimension}
    acceleration_squared_max = 0.0
    @inbounds for index_particle in eachindex(system.forces)
        force = system.forces[index_particle]
        acceleration_squared_max =
            max(acceleration_squared_max,
                dot_in_order(force, force) / system.masses[index_particle])
    end
    return sqrt(acceleration_squared_max)
end

"""
    sample_trace!(control, system; is_forced = false)

Sample the run when its step is due, or at once when `is_forced` is set; keep at most
`samples_number_max` samples by thinning in half. A forced sample at a step that is already
in the trace is not repeated.
"""
function sample_trace!(control::RunControl{Dimension}, system::ParticleSystem{Dimension};
                       is_forced::Bool = false) where {Dimension}
    trace = control.trace
    is_forced || control.index_step % trace.steps_number_between_samples == 0 ||
        return nothing
    is_forced && !isempty(trace.indices_step) &&
    last(trace.indices_step) == control.index_step &&
        return nothing
    floor_force = compute_floor_force_compression(
        control.parameters.target.pressure_target,
        compute_diameter_reference(control.parameters, system.diameters), Dimension)
    forces_normal = system.contacts_table.forces_normal
    scale_force = isempty(forces_normal) ? floor_force :
                  max(sum_in_order(forces_normal) / length(forces_normal), floor_force)
    push!(trace.indices_step, control.index_step)
    push!(trace.pressures, compute_pressure_contact(system.contacts_table,
                                                    system.length_box_side, Dimension))
    push!(trace.fractions_packing, compute_volume_total(system.diameters, Dimension) /
                                   system.length_box_side^Dimension)
    push!(trace.forces_residual, find_force_max(system.forces) / scale_force)
    push!(trace.accelerations_max, find_acceleration_max(system))
    push!(trace.energies_kinetic_mean, compute_energy_kinetic_mean_trace(system))
    if length(trace.indices_step) > trace.samples_number_max
        for (index_column, samples) in enumerate(
            (trace.indices_step, trace.pressures, trace.fractions_packing,
             trace.forces_residual, trace.accelerations_max, trace.energies_kinetic_mean))
            samples_kept = samples[1:2:end]
            resize!(samples, length(samples_kept))
            copyto!(samples, samples_kept)
        end
        trace.steps_number_between_samples *= 2
    end
    return nothing
end

"""
    finish_trace!(control, system)

Record the state the run returns, at the step where it stopped, even when that step is not
on the sampling interval, so the last sample of the trace is the packing that `pack()`
returns (§11).
"""
finish_trace!(control::RunControl, system::ParticleSystem) = sample_trace!(control, system;
                                                                           is_forced = true)

"""
    write_checkpoint!(control, system)

Write the restart file when its schedule is due (design §6). Called at a *trial
boundary*, never inside a compression trial: a trial re-runs from the accepted state, so
a checkpoint taken mid-trial would hold a state the run has already left behind and a
resume would diverge from the trajectory it came from. Recording never changes the
trajectory.
"""
function write_checkpoint!(control::RunControl{Dimension},
                           system::ParticleSystem{Dimension}) where {Dimension}
    schedule = control.restart_schedule
    schedule === nothing && return nothing
    is_recording_due(schedule, control.index_step) || return nothing
    pressure = compute_pressure_contact(system.contacts_table, system.length_box_side,
                                        Dimension)
    fraction_packing =
        compute_volume_total(system.diameters, Dimension) / system.length_box_side^Dimension
    results = RunResults(
        pressure, fraction_packing, NaN, NaN, false, :running,
        compute_diameter_reference(control.parameters.particles_size_distribution),
        sum_in_order(diameter -> diameter, system.diameters) / length(system.diameters),
        compute_mass_reference(control.parameters.mass_rule, system.masses),
        control.timestep)
    # Snapshot frames are output (§11), not run state: rewriting every frame collected
    # so far into every restart file makes the I/O quadratic in the frame count. The
    # final write_state and write_packing still store them.
    write_state(control.parameters.restart_file.path, system, control, results;
                snapshots = false)
    advance_schedule!(schedule, control.index_step)
    return nothing
end

"""
    record_step!(control, system)

Called after every step: take a snapshot or render a movie frame when its schedule is due
(design §11). Recording never changes the trajectory.
"""
function record_step!(control::RunControl{Dimension},
                      system::ParticleSystem{Dimension}) where {Dimension}
    sample_trace!(control, system)
    if control.snapshot_schedule !== nothing &&
       is_recording_due(control.snapshot_schedule, control.index_step)
        push!(control.snapshot_frames, build_matrix_from_vectors(system.positions))
        advance_schedule!(control.snapshot_schedule, control.index_step)
    end
    if control.movie_schedule !== nothing &&
       is_recording_due(control.movie_schedule, control.index_step) &&
       control.movie_frames_directory !== nothing
        control.movie_frames_number += 1
        render_frame!(joinpath(control.movie_frames_directory,
                               @sprintf("frame%06d.ppm", control.movie_frames_number)),
                      system, control.movie_size_pixels; shading = control.movie_shading,
                      particles_color = control.movie_particles_color)
        advance_schedule!(control.movie_schedule, control.index_step)
    end
    return nothing
end

"""
    build_matrix_from_vectors(positions) -> Matrix{Float64}

The `D x N` matrix of positions.
"""
build_matrix_from_vectors(positions::Vector{SVector{Dimension,Float64}}) where {Dimension} =
    reduce(hcat, positions)

"""
    finish_movie!(control)

Encode the frames collected during the run into `control.movie_path` with ffmpeg. Without
frames or without ffmpeg it warns and leaves the frames in `control.movie_frames_directory`.
"""
function finish_movie!(control::RunControl)
    control.movie_schedule === nothing && return nothing
    if control.movie_frames_number == 0
        push!(control.warnings, "movie: no frame was recorded (every = " *
              "$(control.parameters.movie.every) steps)")
        return nothing
    end
    path = control.movie_path
    frame_path_pattern = joinpath(control.movie_frames_directory, "frame%06d.ppm")
    # the anti-aliased, shaded frames have gradients; a plain palette quantizes them into
    # visible bands, so build the palette from the whole movie and dither the mapping
    codec_options = endswith(lowercase(path), ".gif") ?
        ["-filter_complex",
         "[0:v]split[a][b];[a]palettegen=max_colors=256:stats_mode=full[p];" *
         "[b][p]paletteuse=dither=sierra2_4a"] :
        ["-pix_fmt", "yuv420p", "-vcodec", "libx264", "-crf", "18", "-preset", "medium",
         "-movflags", "+faststart"]
    inputs = `-framerate $(control.movie_frames_per_second) -i $frame_path_pattern`
    command = `ffmpeg -y $inputs $codec_options $path`
    is_encoded = try
        run(pipeline(command; stdout = devnull, stderr = devnull); wait = true)
        true
    catch
        false
    end
    if is_encoded
        rm(control.movie_frames_directory; force = true, recursive = true)
    else
        push!(control.warnings, "movie: ffmpeg failed; the frames are in " *
              "$(control.movie_frames_directory)")
    end
    return nothing
end
