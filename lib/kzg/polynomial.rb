# frozen_string_literal: true

module KZG
  # Polynomial
  class Polynomial
    attr_reader :coeffs

    # Create new polynomial
    # @param [Array(Integer|BLS::Fr)]
    def initialize(coeffs)
      @coeffs = coeffs.map { |c| c.is_a?(BLS::Fr) ? c : BLS::Fr.new(c) }
    end

    # Create polynomial using lagrange interpolation using (x, y) list.
    # @param [Array(Integer)] x The array of x coordinate. Must not contain the same value
    # twice: no polynomial passes through two different y at one x, and one that repeats an
    # (x, y) pair is under-determined either way.
    # @param [Array(Integer)] y The array of y coordinate. Must be as long as +x+.
    # @return [KZG::Polynomial]
    # @raise [KZG::Error] Occur when x contains a duplicate value, or x and y differ in
    # length.
    def self.lagrange_interpolate(x, y)
      n = x.length
      unless n == y.length
        raise KZG::Error, "x and y must have the same length."
      end

      x = x.map { |i| i.is_a?(BLS::Fr) ? i : BLS::Fr.new(i) }
      y = y.map { |i| i.is_a?(BLS::Fr) ? i : BLS::Fr.new(i) }
      # The product below runs over the differences between x[i] and every other x, so a
      # repeat makes it zero and the division by it undefined. Caught here rather than left
      # to BLS::Fr#invert so that it reads as the input error it is.
      if x.map(&:value).uniq.length < n
        raise KZG::Error, "x contains duplicate value."
      end
      coeffs = Array.new(n, BLS::Fr::ZERO)
      n.times do |i|
        prod = BLS::Fr::ONE
        n.times { |j| prod *= (x[i] - x[j]) unless i == j }
        prod = y[i] / prod
        term = [prod] + Array.new(n - 1, BLS::Fr::ZERO)
        n.times do |j|
          next if i == j
          (n - 1).step(1, -1) do |k|
            term[k] += term[k - 1]
            term[k - 1] *= x[j].negate
          end
        end
        n.times { |j| coeffs[j] += term[j] }
      end
      Polynomial.new(coeffs)
    end

    # Create polynomial from array of x coordinate like f(x) = (x - x0)(x - x1)...(x - xn)
    # @param [Array(Integer)] x An array of x coordinate.
    # @return [KZG::Polynomial]
    # @raise [KZG::Error] Occur when x is empty, which names no roots to build from.
    def self.zero_poly(x)
      raise KZG::Error, "x must not be empty." if x.empty?

      poleis =
        x.map { |v| Polynomial.new([BLS::Fr.new(v).negate, BLS::Fr::ONE]) }
      poleis[1..].inject(poleis.first) { |result, poly| result * poly }
    end

    # Evaluate polynomial for given +x+ using Horner's method.
    # @param [Integer | BLS::Fr] x
    # @return [BLS::Fr] Evaluated value.
    def eval_at(x)
      x = x.is_a?(BLS::Fr) ? x : BLS::Fr.new(x)
      return BLS::Fr::ZERO if coeffs.empty?
      return coeffs.first if x.value.zero?
      last = coeffs.last
      (coeffs.length - 2).step(0, -1) do |i|
        tmp = last * x
        last = tmp + coeffs[i]
      end
      last
    end

    # Returns a new polynomial that is the sum of the given polynomial and this polynomial.
    # @param [KZG::Polynomial] other
    # @return [KZG::Polynomial] Sum of polynomial.
    # @raise ArgumentError
    def add(other)
      unless other.is_a?(Polynomial)
        raise ArgumentError, "add target must be Polynomial"
      end

      sum = process(coeffs, other.coeffs) { |a, b| a + b }
      Polynomial.new(sum)
    end
    alias + add

    # Returns a new polynomial subtracting the given polynomial from self.
    # @param [KZG::Polynomial] other
    # @return [KZG::Polynomial] Subtracted polynomial.
    # @raise ArgumentError
    def sub(other)
      unless other.is_a?(Polynomial)
        raise ArgumentError, "subtract target must be Polynomial"
      end

      Polynomial.new(process(coeffs, other.coeffs) { |a, b| a - b })
    end
    alias - sub

    # Return a new polynomial that multiply self and the given polynomial.
    # @param [KZG::Polynomial] other Other polynomial
    # @return [KZG::Polynomial] Multiplied polynomial
    # @return ArgumentError
    def multiply(other)
      unless other.is_a?(Polynomial)
        raise ArgumentError, "multiply target must be Polynomial"
      end
      # An empty coefficient list is the zero polynomial, and zero times anything is zero.
      # Left to the loop below, an empty operand sizes the result at -1 when both are empty,
      # and otherwise leaves it a row of nils, since the inner loop never runs to fill them.
      return Polynomial.new([]) if coeffs.empty? || other.coeffs.empty?

      new_coeffs = Array.new(coeffs.length + other.coeffs.length - 1)
      coeffs.each.with_index do |a, i|
        other.coeffs.each.with_index do |b, j|
          k = i + j
          new_coeffs[k] = a * b + (new_coeffs[k] || BLS::Fr::ZERO)
        end
      end
      Polynomial.new(new_coeffs)
    end
    alias * multiply

    # Return a new polynomial that divide self and the given polynomial, i.e. self / other.
    # @param [KZG::Polynomial] other Other polynomial
    # @return [KZG::Polynomial] Divided polynomial
    # @return ArgumentError
    # @raise [KZG::Error] Occur when +other+ has no non-zero leading coefficient to divide by.
    def div(other)
      unless other.is_a?(Polynomial)
        raise ArgumentError, "divide target must be Polynomial"
      end
      # The long division below divides by this coefficient once per step. Zero has no
      # inverse, and an empty divisor has no coefficient at all; neither denominator names a
      # polynomial of any degree, so refuse both here rather than reach BLS::Fr#invert.
      if other.coeffs.empty? || other.coeffs.last.value.zero?
        raise KZG::Error, "divisor must have a non-zero leading coefficient."
      end

      a = coeffs.dup
      a_pos = a.length - 1
      b_pos = other.coeffs.length - 1
      diff = a_pos - b_pos
      quotient_poly = []

      while diff >= 0
        quot = a[a_pos] / other.coeffs[b_pos]
        i = b_pos
        while i >= 0
          tmp = quot * other.coeffs[i]
          tmp2 = a[diff + i] - tmp
          a[diff + i] = tmp2
          i -= 1
        end
        quotient_poly[diff] = quot
        a_pos -= 1
        diff -= 1
      end
      Polynomial.new(quotient_poly)
    end
    alias / div

    def ==(other)
      return false unless other.is_a?(Polynomial)
      coeffs == other.coeffs
    end

    private

    def process(a, b)
      length = [a.length, b.length].max
      length.times.map do |i|
        c1 = i < a.length ? a[i] : BLS::Fr::ZERO
        c2 = i < b.length ? b[i] : BLS::Fr::ZERO
        yield(c1, c2)
      end
    end
  end
end
