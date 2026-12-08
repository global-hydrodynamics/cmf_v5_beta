"""Shared rendering-scale helpers for interactive and PNG Map Explorer views."""

from __future__ import annotations

import numpy as np
from matplotlib.collections import PathCollection
from matplotlib.lines import Line2D
from matplotlib.patches import Patch
from matplotlib.text import Text


STYLE_PRESETS = {
    "Standard": (1.0, 1.0),
    "Presentation": (2.0, 1.5),
}


def scaled_values(data, key, scale):
    """Copy a Bokeh source mapping and scale one numeric field if present."""
    result = dict(data)
    if key in result:
        result[key] = [value * scale for value in result[key]]
    return result


def scaled_font_size(value, scale):
    """Scale a Bokeh CSS font size while retaining its original unit."""
    if value is None:
        return value
    text = str(value)
    for unit in ("rem", "px", "pt", "em"):
        if text.endswith(unit):
            try:
                return f"{float(text[:-len(unit)]) * scale:g}{unit}"
            except ValueError:
                return value
    return value


def scale_matplotlib_figure(figure, line_scale=1.0, font_scale=1.0, marker_scale=1.0):
    """Scale existing artists while preserving every artist's relative style."""
    for line in figure.findobj(match=Line2D):
        line.set_linewidth(line.get_linewidth() * line_scale)
        line.set_markeredgewidth(line.get_markeredgewidth() * line_scale)
        line.set_markersize(line.get_markersize() * marker_scale)
    for artist in figure.findobj():
        if hasattr(artist, "get_linewidths") and hasattr(artist, "set_linewidths"):
            widths = artist.get_linewidths()
            if len(widths):
                artist.set_linewidths(np.asarray(widths) * line_scale)
        if isinstance(artist, PathCollection):
            sizes = artist.get_sizes()
            if len(sizes):
                artist.set_sizes(np.asarray(sizes) * marker_scale**2)
        elif isinstance(artist, Patch):
            artist.set_linewidth(artist.get_linewidth() * line_scale)
    for text in figure.findobj(match=Text):
        text.set_fontsize(text.get_fontsize() * font_scale)
        if font_scale > 1.0:
            text.set_clip_on(False)
