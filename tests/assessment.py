"""Exercise the private assessment workflow. Synthetic notes never enter a real ledger."""
import json
import os
from pathlib import Path
from tempfile import TemporaryDirectory

from playwright.sync_api import expect, sync_playwright

from confirmation import read_assessments


def load_file(data):
    with page.expect_file_chooser() as chooser:
        page.click('#assessResume')
    chooser.value.set_files(dict(name='test.json', mimeType='application/json',
                                 buffer=json.dumps(data).encode()))


def field(name):
    return page.locator(f'[data-entry="{name}"]')


def export():
    with page.expect_download() as download:
        page.click('#assessExport')
    download.value.save_as(path)
    return json.loads(path.read_text())


def visit():
    page.goto(os.environ.get('ATLAS_URL', 'http://127.0.0.1:3847/'))
    page.click('#openLab')
    page.click('[data-mode=Assess]')
    expect(page.locator('#assessReady')).to_be_visible(timeout=300000)


with sync_playwright() as pw, TemporaryDirectory() as folder:
    path = Path(folder) / 'test.json'
    browser = pw.chromium.launch(executable_path=os.getenv('CHROMIUM'),
                                 args=['--enable-unsafe-swiftshader'])
    page = browser.new_page(viewport={'width': 1190, 'height': 862})
    page.set_default_timeout(120000)
    expect.set_options(timeout=30000)
    errors, sent = [], []
    page.on('pageerror', lambda e: errors.append(str(e)))
    page.on('websocket', lambda sock: sock.on('framesent', lambda msg: sent.append(str(msg))))
    visit()
    revision = page.evaluate('window.vetReviewId')
    assert len(revision) == 64
    # Each prompt must follow the selected surface and end. Guidance is never evidence.
    for group, cases in {
        'Atlas': [('dog_muscular_teres-major_candidate', 'caudal border', '__unknown__'),
                  ('dog_muscular_teres-minor_candidate', 'infraglenoid', '__unknown__'),
                  ('dog_muscular_extensor-digitorum-lateralis-thoracic_candidate', 'digits III–V', '__unknown__-2'),
                  ('dog_muscular_abductor-digiti-I-longus_candidate', 'metacarpal I', '__unknown__-2'),
                  ('dog_muscular_ulnaris-lateralis_candidate', 'accessory carpal', '__unknown__-2'),
                  ('dog_muscular_flexor-carpi-radialis_candidate', 'palmar bases', '__unknown__-2'),
                  ('dog_muscular_iliopsoas', 'L2 and L3', 'ajvr.25.11.0404'),
                  ('dog_muscular_latissimus-dorsi', 'teres major tuberosity', '__unknown__')],
        'Movement': [('m_latissimus_dors', 'teres major tuberosity', '__unknown__'),
                     ('m_teres_major', 'shared', '__unknown__'),
                     ('m_teres_minor', 'lateral humerus', '__unknown__'),
                     ('m_iliacus', 'arcuate line', 'ajvr.25.11.0404'),
                     ('m_psoas_major', 'L3–L7', 'ajvr.25.11.0404')],
        'Extrinsic': [('Common iliopsoas tendon', 'lesser trochanter', 'ajvr.25.11.0404'),
                      ('Iliacus', 'arcuate line', 'ajvr.25.11.0404'),
                      ('Psoas major', 'L2 and L3', 'ajvr.25.11.0404'),
                      ('Latissimus dorsi', 'teres major tuberosity', '__unknown__')],
        'Interfaces': [('Psoas major', 'L3–L7', 'PMC10291697', 'start'),
                       ('Iliacus', 'arcuate line', 'cranial-thigh', 'start'),
                       ('Latissimus dorsi', 'last two or three ribs', 'javma.246.2.226', 'start'),
                       ('Iliacus', 'Figure 2', 'ajvr.25.11.0404', 'end'),
                       ('Psoas major', 'lesser trochanter', 'ajvr.25.11.0404', 'end'),
                       ('Latissimus dorsi', 'teres major tuberosity', '__unknown__', 'end')]
    }.items():
        page.select_option('#assessGroup', group)
        for name, landmark, source, *end in cases:
            for side in 'RL':
                key = f'{name}_{side}' + (' / ' + end[0] if end else '')
                page.select_option('#assessItem', key)
                assert landmark.lower() in page.inner_text('#assessHint').lower(), key
                assert source in page.get_attribute('#assessReference', 'href'), key
                assert field('decision').input_value() == 'pending'
                assert not field('independent').is_checked()
                assert not field('evidence').input_value() and not field('landmarks').input_value()
    print('Canine attachment prompts and empty records passed on both sides')
    out = os.getenv('CAPTURES')
    if out:
        Path(out).mkdir(parents=True, exist_ok=True)
        page.screenshot(path=Path(out) / 'assessment.png')
    page.click('#assessInside')
    page.click('#assessTwin')
    page.click('#assessStart')
    item = 'Latissimus dorsi_R / start'
    expect(page.locator('#assessItem')).to_have_value(item)
    ids = {('Interfaces', item)}
    field('decision').select_option('confirmed')
    page.click('#assessSave')
    expect(page.locator('#assessResult')).to_contain_text('Confirmation needs')
    marker = 'PRIVATE_TEST_ONLY_953'
    field('decision').select_option('visual')
    field('landmarks').fill(marker)
    page.click('#assessSave')
    expect(page.locator('#assessCount')).to_contain_text('0 / 132')
    visual = export()
    assert visual['entries'][0]['landmarks'] == marker
    assert not read_assessments(path, revision, ids)
    field('decision').select_option('pending')
    page.click('#assessSave')
    for data in [dict(visual, revision='outdated'), dict(visual, entries=visual['entries'] * 2)]:
        load_file(data)
        expect(page.locator('#assessStatus')).to_contain_text(
            'different model' if data['revision'] != revision else 'duplicate')
        expect(page.locator('#assessCount')).to_contain_text('0 assessed')
    load_file(visual)
    expect(page.locator('#assessStatus')).to_contain_text('Restored 1')
    expect(field('landmarks')).to_have_value(marker)
    field('reviewer').fill(marker)
    field('evidence').fill(marker)
    field('decision').select_option('confirmed')
    field('independent').check()
    page.click('#assessSave')
    expect(page.locator('#assessCount')).to_contain_text('1 / 132')
    data = export()
    assert read_assessments(path, revision, ids) == ids
    for bad in [dict(data, revision='other'), dict(data, entries=data['entries'] * 2),
                dict(data, entries=[dict(data['entries'][0], evidence='')]),
                dict(data, entries=[dict(data['entries'][0], surface='unknown')])]:
        path.write_text(json.dumps(bad))
        try:
            read_assessments(path, revision, ids)
        except ValueError:
            continue
        raise AssertionError('Accepted an invalid review')
    field('decision').select_option('correction')
    page.click('#assessSave')
    export()
    assert not read_assessments(path, revision, ids)
    expect(page.locator('#assessCount')).to_contain_text('0 / 132')
    page.click('#assessTotals summary')
    page.click('#nextFlag')
    expect(page.locator('#assessFlag')).to_contain_text('gap')
    print('Save, resume, flag, correction, independent evidence and invalid file checks passed')
    totals = {}
    for group in ['Atlas', 'Attachments', 'Junctions', 'Interfaces', 'Extrinsic', 'Movement']:
        page.select_option('#assessGroup', group)
        totals[group] = page.evaluate("""()=>{
          const items=document.querySelector('#assessItem');
          for (const option of items.options){
            items.value=option.value;items.dispatchEvent(new Event('change'));
            if(document.querySelector('#assessSave').disabled ||
               document.querySelector('#assessResult').textContent)
              throw Error('Unavailable '+option.value);
          }
          return items.length;
        }""")
        print(group, totals[group], 'selectable')
    assert list(totals.values()) == [272, 132, 32, 132, 68, 425]
    page.set_viewport_size({'width': 390, 'height': 844})
    page.select_option('#assessGroup', 'Interfaces')
    page.click('#assessTotals summary')
    page.click('#assessNext')
    assert page.locator('#lab aside').evaluate('e=>e.scrollWidth<=e.clientWidth')
    if out:
        page.screenshot(path=Path(out) / 'phone.png')
    page.click('[data-mode=Review]')
    expect(page.locator('#photoTool')).to_be_visible()
    page.click('[data-mode=Assess]')
    expect(page.locator('#assessReady')).to_be_visible()
    assert sent and not any(marker in msg for msg in sent)
    assert not errors, errors
    print('Mobile layout, tab switch and private note checks passed')
    browser.close()
