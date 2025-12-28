# frozen_string_literal: true

module Folio
  module FuzzyMatching
    class << self
      # Performs fuzzy string matching
      # Returns a score (higher is better match), or nil if no match
      def match(pattern, text)
        return 0 if pattern.nil? || pattern.empty?
        return nil if text.nil? || text.empty?

        pattern = pattern.downcase
        text = text.downcase

        # Exact match gets highest score
        return 1000 if text == pattern

        # Contains match
        return 500 if text.include?(pattern)

        # Fuzzy match - all characters must appear in order
        pattern_idx = 0
        score = 0
        consecutive = 0
        last_match_idx = -1

        text.each_char.with_index do |char, idx|
          next unless pattern_idx < pattern.length

          if char == pattern[pattern_idx]
            pattern_idx += 1
            # Bonus for consecutive matches
            if last_match_idx == idx - 1
              consecutive += 1
              score += consecutive * 10
            else
              consecutive = 0
            end
            # Bonus for matching at start
            score += 20 if idx == 0
            # Bonus for matching after separator
            score += 15 if idx.positive? && ' _-'.include?(text[idx - 1])
            score += 1
            last_match_idx = idx
          end
        end

        # All pattern characters must be found
        pattern_idx == pattern.length ? score : nil
      end

      # Compare two strings for fuzzy sorting
      def compare(pattern, a, b)
        score_a = match(pattern, a) || -1
        score_b = match(pattern, b) || -1
        score_b <=> score_a
      end
    end
  end
end
