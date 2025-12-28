# frozen_string_literal: true

module Folio
  module UI
    # Preview widget for notebook icons
    class NotebookPreview < Gtk::DrawingArea
      attr_accessor :color, :icon_type, :icon_name, :custom_label, :notebook_name

      def initialize
        super

        @color = Gdk::RGBA.new.tap { |c| c.parse('#2ec27eff') }
        @icon_type = NotebookIconType::DEFAULT
        @icon_name = nil
        @custom_label = nil
        @notebook_name = 'Notebook'

        set_size_request(48, 48)
        set_draw_func { |widget, cr, width, height| draw(cr, width, height) }
      end

      def update
        queue_draw
      end

      private

      def draw(cr, width, height)
        # Draw background circle
        Gdk.cairo_set_source_rgba(cr, @color)
        cr.arc(width / 2.0, height / 2.0, [width, height].min / 2.0 - 2, 0, 2 * Math::PI)
        cr.fill

        # Draw icon/text
        cr.set_source_rgb(1, 1, 1)

        text = get_display_text
        return unless text && !text.empty?

        cr.select_font_face('Sans', Cairo::FONT_SLANT_NORMAL, Cairo::FONT_WEIGHT_BOLD)

        font_size = case text.length
                    when 1 then 24
                    when 2 then 18
                    else 14
                    end
        cr.set_font_size(font_size)

        extents = cr.text_extents(text)
        x = (width - extents.width) / 2 - extents.x_bearing
        y = (height - extents.height) / 2 - extents.y_bearing

        cr.move_to(x, y)
        cr.show_text(text)
      end

      def get_display_text
        case @icon_type
        when NotebookIconType::FIRST
          @notebook_name[0]&.upcase
        when NotebookIconType::INITIALS
          get_initials(@notebook_name, ' ')
        when NotebookIconType::INITIALS_CAMEL_CASE
          get_initials_camel(@notebook_name)
        when NotebookIconType::INITIALS_SNAKE_CASE
          get_initials(@notebook_name, '_')
        when NotebookIconType::CUSTOM_ICON
          @custom_label || @notebook_name[0]&.upcase
        else
          @notebook_name[0]&.upcase
        end
      end

      def get_initials(name, separator)
        parts = name.split(separator)
        parts.map { |p| p[0] }.join.upcase[0..1]
      end

      def get_initials_camel(name)
        initials = name.scan(/[A-Z]/).join
        initials = name[0] if initials.empty?
        initials.upcase[0..1]
      end
    end
  end
end
