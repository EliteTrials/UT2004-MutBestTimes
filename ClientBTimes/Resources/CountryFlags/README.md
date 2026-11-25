# Country flag textures

These 128x128 textures were rasterized from the 4:3 SVG flags in `lipis/flag-icons` 7.6.0.
The source collection identifies 249 ISO 3166-1 alpha-2 entries; Kosovo (`XK`) is included as
an additional commonly used code. When a flag source changes, the client build generates a
resource class, imports the flags with DXT1 compression, compiles that class into a `.u` package,
and renames the package to `BTClientCountryFlags.utx`. The client build embeds this package into
`ClientBTimes`. If the flag sources are unchanged, `make` reuses the existing package. The
`BTClient_CountryFlags` class resolves textures by country code. Flags render from the 128x96
flag area; the remaining 32 rows repeat the bottom edge to keep the texture power-of-two
without contaminating filtered edges.

Source: <https://github.com/lipis/flag-icons>
License: MIT. The attribution and license notice are embedded as a comment in
`Classes/BTClient_CountryFlags.uc` and included in `LICENSE`.

The previous package contained 171 textures. Six codes are not current ISO alpha-2 codes:
`AN`, `CS`, `TI`, `TP`, `UK`, and `YU`. `UK` resolves to `GB`, and `TP` resolves to `TL`.
`AN`, `CS`, `TI`, and `YU` have no unambiguous current flag, so historic codes fall back to
their text code in the leaderboard.
