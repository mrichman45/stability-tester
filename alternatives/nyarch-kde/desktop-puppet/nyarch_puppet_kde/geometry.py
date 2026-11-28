"""The part of the screen the pet takes clicks on: the model's bounds, as DesktopPuppet computes them."""
from __future__ import annotations

AREA_JS = ("model_proxy.internalModel.width + ',' + model_proxy.internalModel.height + ',' + "
           "model_proxy.position._x + ',' + model_proxy.position._y + ',' + model_proxy.scale._x")


def model_area(js_result: str, extra_w: float, extra_h: float) -> tuple[int, int, int, int] | None:
    """x, y, width, height of the clickable area from AREA_JS's result, or None if it's unusable.

    Same maths as DesktopPuppet: the model's size times its scale, narrowed by the "extra
    scaling" settings (the model's box is much wider than the character), kept centred.
    """
    try:
        w, h, x, y, scale = (float(v) for v in str(js_result).split(","))
    except ValueError:
        return None
    if min(w, h, scale) <= 0:
        return None
    full_w, full_h = scale * w, scale * h
    area_w, area_h = full_w * extra_w, full_h * extra_h
    ax = x + (full_w - area_w) / 2
    ay = y - (full_h - area_h) / 2
    return int(ax), int(ay), max(1, int(area_w)), max(1, int(area_h))
