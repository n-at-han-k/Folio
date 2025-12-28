# frozen_string_literal: true

module Folio
  module UI
    # Sorter for fuzzy string matching in search
    class FuzzyStringSorter < Gtk::Sorter
      attr_accessor :target

      def initialize
        super
        @target = nil
      end

      def compare(item_a, item_b)
        return Gtk::Ordering::EQUAL unless @target && !@target.empty?

        name_a = item_a.respond_to?(:name) ? item_a.name : item_a.to_s
        name_b = item_b.respond_to?(:name) ? item_b.name : item_b.to_s

        result = FuzzyMatching.compare(@target, name_a, name_b)

        case result
        when -1 then Gtk::Ordering::SMALLER
        when 1 then Gtk::Ordering::LARGER
        else Gtk::Ordering::EQUAL
        end
      end

      def order
        Gtk::SorterOrder::PARTIAL
      end

      def target=(value)
        @target = value
        changed(Gtk::SorterChange::DIFFERENT)
      end
    end
  end
end
