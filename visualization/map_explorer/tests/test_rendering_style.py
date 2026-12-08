import unittest

from matplotlib.figure import Figure

from rendering_style import scaled_font_size, scaled_values, scale_matplotlib_figure


class RenderingStyleTests(unittest.TestCase):
    def test_bokeh_values_and_fonts_scale_without_changing_other_fields(self):
        source = {"width": [0.5, 2.0], "color": ["red", "blue"]}
        scaled = scaled_values(source, "width", 2.0)
        self.assertEqual(scaled, {"width": [1.0, 4.0], "color": ["red", "blue"]})
        self.assertEqual(source["width"], [0.5, 2.0])
        self.assertEqual(scaled_font_size("13px", 1.5), "19.5px")
        self.assertEqual(scaled_font_size("10pt", 2.0), "20pt")
        self.assertEqual(scaled_font_size("1rem", 1.5), "1.5rem")

    def test_matplotlib_artists_scale_lines_fonts_and_marker_diameters(self):
        figure = Figure()
        axis = figure.add_subplot()
        line, = axis.plot([0, 1], [0, 1], linewidth=2, markersize=6, marker="o")
        scatter = axis.scatter([0.5], [0.5], s=100, linewidths=0.5)
        label = axis.set_xlabel("Longitude")
        scale_matplotlib_figure(figure, line_scale=2.0, font_scale=1.5, marker_scale=1.5)
        self.assertEqual(line.get_linewidth(), 4.0)
        self.assertEqual(line.get_markersize(), 9.0)
        self.assertEqual(scatter.get_sizes()[0], 225.0)
        self.assertEqual(scatter.get_linewidths()[0], 1.0)
        self.assertEqual(label.get_fontsize(), 15.0)
