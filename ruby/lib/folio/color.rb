# frozen_string_literal: true

module Folio
  # Color conversion utilities
  module Color
    RGB = Struct.new(:r, :g, :b)
    HSL = Struct.new(:h, :s, :l)
    HSV = Struct.new(:h, :s, :v)

    class << self
      def rgba_to_rgb(rgba)
        RGB.new(rgba.red, rgba.green, rgba.blue)
      end

      def rgb_to_rgba(rgb, alpha = 1.0)
        rgba = Gdk::RGBA.new
        rgba.red = rgb.r
        rgba.green = rgb.g
        rgba.blue = rgb.b
        rgba.alpha = alpha
        rgba
      end

      def rgb_to_hsl(rgb)
        r = rgb.r
        g = rgb.g
        b = rgb.b

        max = [r, g, b].max
        min = [r, g, b].min
        l = (max + min) / 2.0

        if max == min
          h = s = 0.0
        else
          d = max - min
          s = l > 0.5 ? d / (2.0 - max - min) : d / (max + min)

          h = case max
              when r then ((g - b) / d + (g < b ? 6 : 0)) / 6.0
              when g then ((b - r) / d + 2) / 6.0
              when b then ((r - g) / d + 4) / 6.0
              end
        end

        HSL.new(h, s, l)
      end

      def hsl_to_rgb(hsl)
        h = hsl.h
        s = hsl.s
        l = hsl.l

        if s == 0
          return RGB.new(l, l, l)
        end

        q = l < 0.5 ? l * (1 + s) : l + s - l * s
        p = 2 * l - q

        r = hue_to_rgb(p, q, h + 1.0 / 3.0)
        g = hue_to_rgb(p, q, h)
        b = hue_to_rgb(p, q, h - 1.0 / 3.0)

        RGB.new(r, g, b)
      end

      def rgb_to_hsv(rgb)
        r = rgb.r
        g = rgb.g
        b = rgb.b

        max = [r, g, b].max
        min = [r, g, b].min
        v = max

        d = max - min
        s = max == 0 ? 0 : d / max

        if max == min
          h = 0.0
        else
          h = case max
              when r then (g - b) / d + (g < b ? 6 : 0)
              when g then (b - r) / d + 2
              when b then (r - g) / d + 4
              end
          h /= 6.0
        end

        HSV.new(h, s, v)
      end

      def hsv_to_rgb(hsv)
        h = hsv.h
        s = hsv.s
        v = hsv.v

        i = (h * 6).floor
        f = h * 6 - i
        p = v * (1 - s)
        q = v * (1 - f * s)
        t = v * (1 - (1 - f) * s)

        case i % 6
        when 0 then RGB.new(v, t, p)
        when 1 then RGB.new(q, v, p)
        when 2 then RGB.new(p, v, t)
        when 3 then RGB.new(p, q, v)
        when 4 then RGB.new(t, p, v)
        when 5 then RGB.new(v, p, q)
        end
      end

      def luminance(rgb)
        0.2126 * rgb.r + 0.7152 * rgb.g + 0.0722 * rgb.b
      end

      private

      def hue_to_rgb(p, q, t)
        t += 1.0 if t < 0
        t -= 1.0 if t > 1

        return p + (q - p) * 6 * t if t < 1.0 / 6.0
        return q if t < 1.0 / 2.0
        return p + (q - p) * (2.0 / 3.0 - t) * 6 if t < 2.0 / 3.0

        p
      end
    end
  end
end
