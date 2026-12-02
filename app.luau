-- The repository as a zgx app, for `zgx test .` (tests/*.test.luau) and
-- `zgx run .`: the gallery. zgx.json lends `horizon/` as the `horizon`
-- package, so scripts mounted from any folder here (tests' fixtures, the
-- gallery) require it as `@horizon`.
return require("./gallery/gallery")
