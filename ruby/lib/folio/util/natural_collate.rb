# frozen_string_literal: true

module Folio
  module NaturalCollate
    class << self
      # Natural string comparison (handles numbers correctly)
      # e.g., "note2" < "note10" instead of "note10" < "note2"
      def compare(a, b)
        tokenize(a) <=> tokenize(b)
      end

      private

      def tokenize(str)
        return [] if str.nil?

        tokens = []
        current = ''
        in_number = false

        str.each_char do |char|
          is_digit = char.match?(/\d/)

          if is_digit != in_number && !current.empty?
            tokens << (in_number ? current.to_i : current.downcase)
            current = ''
          end

          current += char
          in_number = is_digit
        end

        tokens << (in_number ? current.to_i : current.downcase) unless current.empty?
        tokens
      end
    end
  end
end
