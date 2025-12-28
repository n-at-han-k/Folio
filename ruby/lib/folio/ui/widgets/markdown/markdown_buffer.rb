# frozen_string_literal: true

module Folio
  module UI
    # Custom buffer for markdown editing
    class MarkdownBuffer < GtkSource::Buffer
      def initialize(text = nil)
        super()
        self.text = text if text
      end

      def get_all_text
        start_iter = get_start_iter
        end_iter = get_end_iter
        get_text(start_iter, end_iter, true)
      end
    end
  end
end
