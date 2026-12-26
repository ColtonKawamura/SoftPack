using Documenter

# Build the SoftPack documentation: `julia --project=docs docs/make.jl`
makedocs(; sitename = "SoftPack", authors = "Colton Kawamura", modules = Module[],
         repo = Documenter.Remotes.GitHub("ColtonKawamura", "SoftPack"),
         format = Documenter.HTML(
             ; prettyurls = get(ENV, "CI", nothing) == "true",
             canonical = "https://coltonkawamura.github.io/SoftPack/", edit_link = "main",
             inventory_version = "dev", mathengine = Documenter.KaTeX(),
             assets = ["assets/custom.css", "assets/mermaid-init.js",]),
         pages =
             ["Home" => "index.md",
              "pack()" =>
              ["Overview" => "pack/index.md",
               "Available options" =>
               ["Overview" => "pack/options/index.md",
                "`dimension`" => "pack/options/dimension.md",
                "`particles_number`" => "pack/options/particles_number.md",
                "`particles_size_distribution`" =>
                ["Overview" => "pack/options/particles_size_distribution/index.md",
                 "`Bidisperse()`" =>
                 "pack/options/particles_size_distribution/Bidisperse.md",
                 "`UniformPolydisperse()`" =>
                 "pack/options/particles_size_distribution/UniformPolydisperse.md",
                 "`Monodisperse()`" =>
                 "pack/options/particles_size_distribution/Monodisperse.md",],
                "`particles_diameters`" => "pack/options/particles_diameters.md",
                "`law_contact`" => ["Overview" => "pack/options/law_contact/index.md",
                                    "`Hookean()`" => "pack/options/law_contact/Hookean.md",
                                    "`Hertzian()`" =>
                                    "pack/options/law_contact/Hertzian.md",],
                "`friction_model`" =>
                ["Overview" => "pack/options/friction_model/index.md",
                 "`CundallStrack()`" => "pack/options/friction_model/CundallStrack.md",
                 "`Mindlin()`" => "pack/options/friction_model/Mindlin.md",],
                "`mass_rule`" => ["Overview" => "pack/options/mass_rule/index.md",
                             "`EqualMass()`" => "pack/options/mass_rule/EqualMass.md",
                             "`Density()`" => "pack/options/mass_rule/Density.md",],
                "`target`" => ["Overview" => "pack/options/target/index.md",
                               "`Pressure()`" => "pack/options/target/Pressure.md",],
                "`boundary`" => ["Overview" => "pack/options/boundary/index.md",
                                 "`Periodic()`" => "pack/options/boundary/Periodic.md",
                                 "`Walls()`" => "pack/options/boundary/Walls.md",],
                "`initial_state`" =>
                ["Overview" => "pack/options/initial_state/index.md",
                 "`Dilute()`" => "pack/options/initial_state/Dilute.md",],
                "`protocol`" => ["Overview" => "pack/options/protocol/index.md",
                                 "`IsotropicCompression()`" =>
                                 "pack/options/protocol/IsotropicCompression.md",],
                "`convergence_criteria`" =>
                ["Overview" => "pack/options/convergence_criteria/index.md",
                 "`RelativeForce()`" =>
                 "pack/options/convergence_criteria/RelativeForce.md",
                 "`LeidenAcceleration()`" =>
                 "pack/options/convergence_criteria/LeidenAcceleration.md",
                 "`KineticEnergy()`" =>
                 "pack/options/convergence_criteria/KineticEnergy.md",
                 "`RestartTest()`" => "pack/options/convergence_criteria/RestartTest.md",
                 "Your own test function" =>
                 "pack/options/convergence_criteria/custom_test.md",],
                "`tolerance_pressure`" => "pack/options/tolerance_pressure.md",
                "`steps_number_max`" => "pack/options/steps_number_max.md",
                "`failure_action`" => "pack/options/failure_action.md",
                "`restart_packing`" => "pack/options/restart_packing.md",
                "`restart_file`" =>
                ["Overview" => "pack/options/restart_file/index.md",
                 "`RestartFile()`" => "pack/options/restart_file/RestartFile.md",],
                "`algorithm`" =>
                ["Overview" => "pack/options/algorithm/index.md",
                 "`FIRE()`" => "pack/options/algorithm/FIRE.md",
                 "`DampedDynamics()`" =>
                 ["Overview" => "pack/options/algorithm/DampedDynamics/index.md",
                  "`damping_model`" =>
                  ["Overview" =>
                   "pack/options/algorithm/DampedDynamics/damping_model/index.md",
                   "`ContactDamping()`" =>
                   "pack/options/algorithm/DampedDynamics/damping_model/ContactDamping.md",
                   "`ViscousRate()`" =>
                   "pack/options/algorithm/DampedDynamics/damping_model/ViscousRate.md",
                   "`RelativeVelocityDamping()`" =>
                   "pack/options/algorithm/DampedDynamics/damping_model/RelativeVelocityDamping.md",],
                  "`drag_model`" =>
                  ["Overview" =>
                   "pack/options/algorithm/DampedDynamics/drag_model/index.md",
                   "`StokesDrag()`" =>
                   "pack/options/algorithm/DampedDynamics/drag_model/StokesDrag.md",],
                  "`integrator`" =>
                  ["Overview" =>
                   "pack/options/algorithm/DampedDynamics/integrator/index.md",
                   "`:centered_velocity_verlet`" =>
                   "pack/options/algorithm/DampedDynamics/integrator/centered_velocity_verlet.md",
                   "`:lagged_velocity_verlet`" =>
                   "pack/options/algorithm/DampedDynamics/integrator/lagged_velocity_verlet.md",
                   "`:semi_implicit_euler`" =>
                   "pack/options/algorithm/DampedDynamics/integrator/semi_implicit_euler.md",],],],
                "`timestep`" =>
                ["Overview" => "pack/options/timestep/index.md",
                 "`CollisionTime()`" => "pack/options/timestep/CollisionTime.md",],
                "`rattlers_criteria`" =>
                ["Overview" => "pack/options/rattlers_criteria/index.md",
                 "`ContactCount()`" => "pack/options/rattlers_criteria/ContactCount.md",
                 "`TwoContact()`" => "pack/options/rattlers_criteria/TwoContact.md",
                 "`ForceFloor()`" => "pack/options/rattlers_criteria/ForceFloor.md",
                 "`Unresolved()`" => "pack/options/rattlers_criteria/Unresolved.md",
                 "Your own rule function" =>
                 "pack/options/rattlers_criteria/custom_rule.md",
                 "`find_rattlers()`" => "pack/options/rattlers_criteria/find_rattlers.md",],
                "`seed`" => "pack/options/seed.md",
                "`threads`" => "pack/options/threads.md",
                "`snapshots`" =>
                ["Overview" => "pack/options/snapshots/index.md",
                 "`Snapshots()`" => "pack/options/snapshots/Snapshots.md",],
                "`movie`" => ["Overview" => "pack/options/movie/index.md",
                              "`Movie()`" => "pack/options/movie/Movie.md",],],
               "`PackParameters()`" => "pack/PackParameters.md",
               "Packing" => "pack/Packing.md",],
              "write_packing()" =>
              ["Overview" => "write_packing/index.md", "`path`" => "write_packing/path.md",
               "`rattlers_file`" => "write_packing/rattlers_file.md",
               "`compression`" => "write_packing/compression.md",
               "`overwrite`" => "write_packing/overwrite.md",],
              "Interoperability" => "interoperability.md",
              "Benchmarks" =>
              ["Overview" => "benchmarks/index.md",
               "Jamming density" => "benchmarks/jamming-density.md",
               "Jamming scaling" => "benchmarks/jamming-scaling.md",
               "Friction (Silbert 2010)" => "benchmarks/friction.md",
               "Shear stability (PRL 2012)" => "benchmarks/shear-modulus.md",
               "Scorecard" => "benchmarks/scorecard.md",],
              "Reference" => ["Naming rules" => "reference/naming.md",
                              "Units and length unit" => "reference/units.md",
                              "Theory pages" => "reference/theory.md",
                              "Notation" => "reference/notation.md",
                              "Images and movies" => "reference/rendering.md",
                              "Figures" => "reference/figures.md",
                              "Tested combinations" => "reference/coverage.md",
                              "References" => "reference/references.md",],
              "Roadmap" => "roadmap.md",])

deploydocs(;
    repo = "github.com/ColtonKawamura/SoftPack.git",
    devbranch = "main",
    versions = nothing,
    push_preview = true,
)