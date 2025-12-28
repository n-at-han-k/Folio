# frozen_string_literal: true

module Folio
  # Information about a notebook (metadata)
  class NotebookInfo
    attr_accessor :name, :color, :icon_type, :icon_name, :time_modified, :custom_icon_label

    def initialize(
      name:,
      color: nil,
      icon_type: NotebookIconType::DEFAULT,
      icon_name: nil,
      time_modified: nil,
      custom_icon_label: nil
    )
      @name = name
      @color = color || default_color
      @icon_type = icon_type
      @icon_name = icon_name
      @time_modified = time_modified || GLib::DateTime.new_now_local
      @custom_icon_label = custom_icon_label
    end

    private

    def default_color
      rgba = Gdk::RGBA.new
      rgba.parse('#2ec27eff')
      rgba
    end
  end
end
