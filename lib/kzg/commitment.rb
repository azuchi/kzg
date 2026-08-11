# frozen_string_literal: true

module KZG
  # KZG commitment
  class Commitment
    attr_reader :setting, :polynomial, :value

    # Create commitment
    # @param [KZG::Setting] setting
    # @param [KZG::Polynomial] polynomial
    # @raise [KZG::Error] Occur when the polynomial has more coefficients than the setup has
    # points to commit them with.
    def initialize(setting, polynomial)
      # Checked here rather than only in from_coeffs, which is not the only way in: the
      # verification path builds its interpolation straight through new, and a coefficient
      # with no point to meet is otherwise a nil that fails as arithmetic.
      if polynomial.coeffs.length > setting.g1_points.length
        raise KZG::Error,
              "coeffs length is greater than the number of secret parameters."
      end

      @setting = setting
      @polynomial = polynomial
      # Seeded with the point at infinity so that the zero polynomial commits to it rather
      # than to nil. compute_proof reaches here with an empty quotient whenever the
      # polynomial is a constant, and that proof goes on to a pairing.
      @value =
        polynomial
          .coeffs
          .map
          .with_index do |c, i|
            c = c.is_a?(BLS::Fr) ? c : BLS::Fr.new(c)
            c.value.zero? ? BLS::PointG1::ZERO : setting.g1_points[i] * c
          end
          .inject(BLS::PointG1::ZERO, &:+)
    end

    # Create commitment using coefficients.
    # @param [KZG::Setting] setting
    # @param [Array(Integer | BLS::Fr)] coeffs Coefficients of polynomial equation.
    # @raise [KZG::Error] Occur when there are more coefficients than setup points, as in new.
    def self.from_coeffs(setting, coeffs)
      Commitment.new(setting, KZG::Polynomial.new(coeffs))
    end

    # Compute KZG proof for polynomial in coefficient form at position x.
    # @param [Integer] x Position
    # @return [BLS::PointG1] Proof.
    def compute_proof(x)
      divisor = Polynomial.new([BLS::Fr.new(x).negate, BLS::Fr::ONE])
      quotient_poly = polynomial / divisor
      Commitment.new(setting, quotient_poly).value
    end

    # Compute KZG multi proof using list of x coordinate.
    # @param [Array(Integer)] x An array of x coordinate.
    # @return [BLS::PointG1]
    def compute_multi_proof(x)
      y = x.map { |i| polynomial.eval_at(i) }
      # compute i(x)
      i_poly = Polynomial.lagrange_interpolate(x, y)
      # compute z(x)
      z_poly = Polynomial.zero_poly(x)
      # compute q(x) = (p(x) - i(x)) / z(x)
      quotient_poly = (polynomial - i_poly) / z_poly
      Commitment.new(setting, quotient_poly).value
    end
  end
end
