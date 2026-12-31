"""Browser regression test. Run against a local app.R instance (see COMPARISON.md)."""
import os
from pathlib import Path
from PIL import Image
from playwright.sync_api import sync_playwright, expect

out = Path(os.environ.get("CAPTURES", "captures"))
out.mkdir(exist_ok=True)
with sync_playwright() as playwright:
    browser = playwright.chromium.launch(
        executable_path=os.getenv("CHROMIUM"),
        args=["--enable-unsafe-swiftshader"],
    )
    page = browser.new_page(viewport={"width": 1440, "height": 900})
    errors = []
    page.on("pageerror", lambda exc: errors.append(str(exc)))
    page.goto(os.environ.get("ATLAS_URL", "http://127.0.0.1:3847"))
    page.set_default_timeout(60000)
    page.click("#openComparison")
    part = page.locator("#comparePart")
    side = page.locator("#compareSide")
    labels = page.locator("#compareLabels span")
    plot = page.locator("#comparePlot")

    def counts(*values):
        actual = labels.all_text_contents()
        assert actual == [f"{n} surface" + ("s" if n != 1 else "") for n in values], (
            actual, page.inner_text("#compareNote"))
        print(part.input_value(), side.input_value(), *values, flush=True)

    def capture(name):
        path = out / f"{name}.png"
        page.screenshot(path=path, clip=plot.bounding_box())
        # Check the actual render. Blank canvas panels can still have valid labels.
        with Image.open(path) as image:
            width, height = image.size
            n = labels.count()
            for i in range(n):
                pane = image.crop((width*i//n, 0, width*(i+1)//n, height))
                assert sum(pane.convert("L").histogram()[:210]) > 500, (name, i)

    expect(part).to_be_enabled(timeout=180000)
    counts(230, 425)
    page.screenshot(path=out / "viewer.png")
    capture("body")
    part.select_option("bones")
    counts(115, 163)
    capture("bones")
    part.select_option("muscles")
    counts(115, 262)
    capture("muscles")
    part.select_option("calf")
    counts(3, 2)
    page.click("#addSpecimen")
    expect(part).to_be_enabled(timeout=660000)
    counts(3, 2, 3)
    capture("calf")
    box = plot.bounding_box()
    page.mouse.move(box["x"] + 150, box["y"] + 240)
    page.mouse.down()
    page.mouse.move(box["x"] + 240, box["y"] + 220, steps=5)
    page.mouse.up()
    page.mouse.wheel(0, -100)
    page.wait_for_timeout(300)
    capture("rotated")
    assert (out / "rotated.png").read_bytes() != (out / "calf.png").read_bytes()
    page.click("#compareReset")
    page.check("#sameScale")
    capture("shared")
    expect(page.locator("#scaleNote")).to_contain_text("Shared")
    page.uncheck("#sameScale")
    page.uncheck("#showCT")
    counts(3, 2)
    page.check("#showCT")
    counts(3, 2, 3)
    for key in ("calf", "gastroc", "flexor", "tibialis", "semi", "biceps", "supra", "infra", "masseter"):
        part.select_option(key)
        for limb in ("L", "R"):
            side.select_option(limb)
            atlas, dog = {"calf": (3, 2), "gastroc": (2, 1)}.get(key, (1, 1))
            ct = [atlas] if limb == "L" and key in ("calf", "gastroc", "flexor") else []
            counts(atlas, dog, *ct)
            if limb == "L" and key in ("gastroc", "flexor", "supra"):
                capture(key)
                page.click("#compareBack")
                capture(key + "-back")
                page.click("#compareReset")
    page.set_viewport_size({"width": 390, "height": 844})
    part.select_option("calf")
    side.select_option("L")
    page.wait_for_timeout(300)
    assert page.locator("#compareDialog").evaluate("d=>d.scrollWidth<=d.clientWidth")
    page.screenshot(path=out / "mobile.png")
    page.set_viewport_size({"width": 1440, "height": 900})
    page.click("#closeComparison")
    page.click('[data-layer="muscular"]')
    expect(page.locator("#status")).to_contain_text("muscle entries", timeout=90000)
    page.check("#sourceReview")
    expect(page.locator("#sourceReviewNote")).to_contain_text("All three source names present")
    page.click("#openComparison")
    part.select_option("body")
    counts(230, 425)
    page.keyboard.press("Escape")
    expect(page.locator("#sourceReview")).to_be_checked()
    assert not errors, errors
    browser.close()
    print("PASS")
