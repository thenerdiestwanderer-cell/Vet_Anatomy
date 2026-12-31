"""Run in-browser checks against a local R/Shiny instance. See COMPARISON.md."""
import json
import os
from pathlib import Path
import sys
from playwright.sync_api import sync_playwright, expect

suite = Path(__file__).with_name(sys.argv[1] + '.js').read_text()
url = os.getenv('ATLAS_URL', 'http://127.0.0.1:3847/')
marker = "part.onchange=side.onchange=refreshComparison;"


def instrument(route):
    # Access the real app's lexical scope for assertions without shipping a test API.
    response = route.fetch()
    source = response.text()
    assert source.count(marker) == 1
    assert source.count('disabled data-layer=') == 2, 'Layer buttons must start disabled'
    route.fulfill(response=response, body=source.replace(marker, marker + '\n' + suite))


with sync_playwright() as pw:
    browser = pw.chromium.launch(executable_path=os.getenv('CHROMIUM'),
                                 args=['--enable-unsafe-swiftshader'])
    page = browser.new_page(viewport={'width': 1050, 'height': 740})
    page.context.grant_permissions(["local-network-access"], origin=url)
    page.set_default_timeout(90000)
    errors = []
    page.on('pageerror', lambda exc: errors.append(str(exc)))
    page.on('console', lambda msg: print(msg.text, flush=True)
            if msg.text.startswith('QA ') or msg.type == 'error' else None)
    page.route(url, instrument)
    page.goto(url, wait_until='domcontentloaded')
    # Click immediately. Playwright must wait for the app to enable this button.
    page.click('[data-layer="muscular"]')
    expect(page.locator('#status')).to_contain_text('muscle entries', timeout=90000)
    print(page.inner_text('#status'), flush=True)
    if sys.argv[1] == 'surfaces':
        page.click('#openComparison')
        page.click('#addSpecimen', timeout=180000)
        print('Loading CT references', flush=True)
        expect(page.locator('#compareLabels strong')).to_have_count(3, timeout=660000)
    rows = page.evaluate('window.runChecks()')
    Path(sys.argv[2]).write_text(json.dumps(rows, indent=2))
    browser.close()
    failures = [r for r in rows if r['failed']]
    print(len(rows), 'groups,', sum(r['passed'] for r in rows), 'passed,',
          sum(r['failed'] for r in rows), 'failed')
    for row in failures[:10]:
        print(str(row)[:350])
    if errors or failures or not rows or any(r['passed'] < 100 for r in rows):
        raise SystemExit(errors or 'Failed or incomplete coverage')
