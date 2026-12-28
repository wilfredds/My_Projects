#!/usr/bin/env python3
"""Print resume.html to assets/francis-wilfred-antiporda-cv.pdf.

The page is the source and the PDF is a print of it, so the two cannot say
different things. Run this after any change to resume.html or to the print
styles, then look at both pages.

Chromium embeds a variable font as drawings of its letters (Type 3), which some
readers space badly. So each weight the page uses is first cut from Overpass as
an ordinary font, for the PDF only.

Needs Playwright with its Chromium, and fonttools with brotli.
Usage, from anywhere: python3 portfolio/tools/make-resume-pdf.py
To use another Chromium or Chrome, put its path in CHROMIUM.
"""
import functools
import http.server
import io
import os
import re
import threading
from pathlib import Path

from fontTools.ttLib import TTFont
from fontTools.varLib import instancer
from playwright.sync_api import sync_playwright

SITE = Path(__file__).resolve().parent.parent
PDF = SITE / 'assets/francis-wilfred-antiporda-cv.pdf'


class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass


@functools.lru_cache
def cut(weight):
    """One weight of Overpass as a plain TrueType font."""
    font = instancer.instantiateVariableFont(
        TTFont(SITE / 'assets/fonts/overpass-latin.woff2'), {'wght': weight})
    for record in font['name'].names:
        if record.nameID in (1, 16):
            record.string = f'Overpass {weight}'
        if record.nameID in (4, 6):
            record.string = f'Overpass-{weight}'
    font.flavor = None
    out = io.BytesIO()
    font.save(out)
    return out.getvalue()


def main():
    handler = functools.partial(Quiet, directory=str(SITE))
    server = http.server.ThreadingHTTPServer(('127.0.0.1', 0), handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()

    with sync_playwright() as p:
        # None means the Chromium that Playwright installed.
        browser = p.chromium.launch(executable_path=os.environ.get('CHROMIUM'))
        # A context of its own that may add a style tag; the live site forbids it.
        page = browser.new_context(bypass_csp=True).new_page()
        page.route('**/__weight/*.ttf', lambda route: route.fulfill(
            body=cut(int(re.search(r'(\d+)\.ttf', route.request.url)[1])),
            content_type='font/ttf'))
        page.goto(f'http://127.0.0.1:{server.server_port}/resume.html', wait_until='networkidle')
        page.emulate_media(media='print')
        weights = page.evaluate(
            "[...new Set([...document.querySelectorAll('.cv, .cv *')].map(e => +getComputedStyle(e).fontWeight))]")
        faces = ''.join(
            f"@font-face{{font-family:'Overpass CV';src:url('/__weight/{w}.ttf');font-weight:{w}}}"
            for w in weights)
        page.add_style_tag(content=faces + ".cv,.cv *{font-family:'Overpass CV'!important}")
        # Printing before the fonts arrive embeds whatever the computer had.
        page.evaluate(
            "ws => Promise.all(ws.map(w => document.fonts.load(`${w} 16px 'Overpass CV'`)))", weights)
        page.wait_for_timeout(300)
        page.pdf(path=str(PDF), format='A4', print_background=True,
                 prefer_css_page_size=True, tagged=True, outline=True)
        browser.close()
    server.shutdown()

    data = PDF.read_bytes()
    pages = len(re.findall(rb'/Type\s*/Page\b', data))
    print(f'{PDF.relative_to(SITE.parent)}: {pages} pages, {len(data) // 1024} KB, weights {sorted(weights)}')
    if pages != 2:
        raise SystemExit('The résumé is meant to fit two pages. Tighten the text or the print styles.')


if __name__ == '__main__':
    main()
