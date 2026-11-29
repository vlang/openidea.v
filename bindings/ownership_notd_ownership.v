module bindings

// These bindings transfer owned arguments and results and borrow codec inputs.
// Enforce the mode that checks those contracts for every importing program.
$compile_error('OpenIDEA bindings require V ownership mode; compile with v -ownership')
