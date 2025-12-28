# frozen_string_literal: true

module Folio
  module UI
    # Color theme selector widget
    class ThemeSelector < Gtk::Box
      COLORS = [
        '#2ec27e', '#f6d32d', '#ff7800', '#e01b24', '#9141ac',
        '#1c71d8', '#3d3846', '#a51d2d', '#613583', '#c061cb',
        '#1a5fb4', '#26a269', '#cd9309', '#e66100', '#865e3c'
      ].freeze

      attr_reader :selected_color

      def initialize(current_color = nil)
        super(orientation: :horizontal, spacing: 6)

        @selected_color = current_color || default_color
        @buttons = []

        setup_colors
      end

      def selected_color=(rgba)
        @selected_color = rgba
        update_selection
      end

      private

      def default_color
        rgba = Gdk::RGBA.new
        rgba.parse(COLORS.first)
        rgba
      end

      def setup_colors
        COLORS.each do |hex|
          color = Gdk::RGBA.new
          color.parse(hex)

          button = Gtk::Button.new
          button.add_css_class('circular')
          button.add_css_class('flat')

          # Create colored drawing area
          drawing = Gtk::DrawingArea.new
          drawing.set_size_request(24, 24)
          drawing.set_draw_func do |_widget, cr, width, height|
            Gdk.cairo_set_source_rgba(cr, color)
            cr.arc(width / 2.0, height / 2.0, 10, 0, 2 * Math::PI)
            cr.fill
          end

          button.child = drawing
          button.signal_connect('clicked') do
            @selected_color = color
            update_selection
            signal_emit('color-selected')
          end

          @buttons << { button: button, color: color }
          append(button)
        end

        update_selection
      end

      def update_selection
        @buttons.each do |item|
          if colors_equal?(item[:color], @selected_color)
            item[:button].add_css_class('suggested-action')
          else
            item[:button].remove_css_class('suggested-action')
          end
        end
      end

      def colors_equal?(a, b)
        return false unless a && b

        (a.red - b.red).abs < 0.01 &&
          (a.green - b.green).abs < 0.01 &&
          (a.blue - b.blue).abs < 0.01
      end
    end
  end
end
