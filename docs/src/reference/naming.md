# Naming rules

*Up:* [SoftPack](../index.md)

Every name follows one pattern, so a setting can be guessed instead of looked up
[JuliaStyle].

- **Types are CamelCase.** A setting is a type, and its name says what it is:
  `Hookean`, `CundallStrack`, `DampedDynamics`, `RestartFile`.
- **Keywords, fields and variables are snake_case, in full words.** No symbols from a
  paper's notation and no abbreviations: `coefficient_friction`, not `mu`; `strain_step`,
  not `deps`; `tolerance_force`, not `tol`.
- **A quantity starts with its kind.** `coefficient_friction`, `tolerance_force`,
  `tolerance_pressure`, `pressure_target`, `fraction_packing`, `stiffness_normal`. The name
  says what sort of number it is first, and the settings of one kind sort together.
- **A count is the thing, then `number`.** `particles_number`, `steps_number_max`,
  `contacts_number_per_particle`. A name never contains "of".
- **A choice starts with its subject.** `convergence_criteria`, `friction_model`,
  `damping_model`, `mass_rule`, `rattlers_criteria`.
- **Booleans read as statements.** `has_friction = false` on a wall is read as "the wall has
  no friction"; also `use_cone_test`, `allow_attraction`, `is_rattler`.
- **No units in names.** The run is in reduced units, and a name with a unit would lie when
  the unit changes.
- **Functions are verbs.** `write_packing`, `find_rattlers`, `render_frame!`. A function
  that changes its argument ends in `!`.
- **An index says what it counts.** `index_particle`, `index_contact`, `index_axis`.
- **One quantity, one name.** The keyword, the field of the [`Packing`](../pack/Packing.md),
  the entry in an HDF5 file and the column of a CSV file are spelled the same.
- **A page is named after the thing it documents.** The page for a keyword is the keyword
  (`dimension.md`); the page for a choice is the constructor (`Hookean.md`).

A new setting that breaks these rules should be renamed before it is merged.

## References

- **[JuliaStyle]** The Julia Project. *Style Guide, The Julia Language manual*. <https://docs.julialang.org/en/v1/manual/style-guide/>. Accessed 2026-11-18.
