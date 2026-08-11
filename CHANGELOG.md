## [Unreleased]

## [0.4.0] - 2026-08-11

### Added

- `KZG.decode_field_element`, which reads the canonical 32 byte big endian encoding of a
  field element and refuses everything else. `BLS::Fr` reduces modulo the group order, which
  is right for an element built in memory and wrong for one arriving as bytes: it would
  otherwise leave `1` and `1 + BLS::Curve::R` as two spellings of a single claim, either of
  which verifies against the other's proof. This is the scalar counterpart of
  `BLS::PointG1.from_hex`.
- The EIP-4844 reference vectors for `verify_kzg_proof` are run against
  `KZG::Setting#valid_proof?`, which verifies with the same pairing equation.

### Changed

- Require bls12-381 0.4.0, whose `from_hex` refuses a point outside the prime-order subgroup
  and a non-canonical encoding of one.
- `KZG::Setting#valid_proof?` and `#valid_multi_proof?` answer `false` where they used to
  raise, so that untrusted input cannot turn into an exception: for a proof or a commitment
  at infinity, outside the prime-order subgroup, or of the wrong type, and for an `x` that
  repeats, that does not pair up with `y`, or that the setup is too small to open. They also
  check the subgroup themselves, which only `from_hex` did before and only for callers that
  deserialize from hex.
- `KZG::Commitment` commits the zero polynomial to the point at infinity rather than to
  `nil`, which `#compute_proof` returns for a constant polynomial.
- `KZG::Setting.new`, `KZG::Commitment.new`, `KZG::Polynomial#div` and `#multiply` raise
  `KZG::Error` for arguments that used to fail later as arithmetic on a nil.
- `KZG.setup_params` raises `KZG::Error` for an `n` below 2, which built a setting that could
  verify nothing, and for a secret that is a multiple of the group order.

## [0.1.0] - 2021-04-11

- Initial release
