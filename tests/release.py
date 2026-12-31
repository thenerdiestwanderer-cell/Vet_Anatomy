"""Run a fixed six-family sample and a separate full-inventory review."""
from hashlib import sha256
import io
import json
import math
import os
from pathlib import Path
import sys
import zipfile
from playwright.sync_api import sync_playwright, expect


def lower_bound(passed, n=300, alpha=.05/6):
    # Invert P(Binomial(n, p) >= passed) for the one-sided exact bound.
    lo, hi = 0., 1.
    for _ in range(52):
        p = (lo + hi) / 2
        tail = sum(math.comb(n, k) * p**k * (1-p)**(n-k) for k in range(passed, n+1))
        if tail < alpha:
            lo = p
        else:
            hi = p
    return lo


def check_attachments(report):
    scan = report['attachments']
    assert not scan['errors'], scan['errors']
    paths = scan['rows']
    assert len(paths) == 144
    assert sum(r['existing'] for r in paths.values()) == 12
    assert sum(r['startMm'] is not None for r in paths.values()) == 128
    assert sum(r['endMm'] is not None for r in paths.values()) == 130
    assert sum(r['junctionMm'] is not None for r in paths.values()) == 14
    for key, row in paths.items():
        assert row['status'] == 'Unconfirmed' and not row['manual']
        assert not row['flags'] and not row['crossings'] and row['minAreaMm2'] > 0, key
        assert row['to'].endswith(key[-2:])
        if row['from']:
            assert row['from'].endswith(key[-2:])
        for field in ('startMm', 'endMm', 'junctionMm'):
            if row[field] is not None:
                assert 0 <= row[field] <= .05, (key, field)
    origins = {
        'extensor-carpi-radialis': ['humerus'], 'extensor-digitorum-communis': ['humerus'],
        'flexor-carpi-ulnaris': ['humerus', 'ulna'], 'extensor-digitorum-longus': ['femur'],
        'tibialis-cranialis': ['tibia'], 'fibularis-longus': ['tibia', 'fibula'],
        'extensor-digitorum-lateralis': ['fibula'], 'flexor-digitorum-profundus-pelvic_lateral': ['tibia', 'fibula'],
        'flexor-digitorum-profundus-pelvic_medial': ['tibia'], 'flexor-digitorum-superficialis-pelvic': ['femur'],
        'gastrocnemius_lateral': ['femur'], 'gastrocnemius_medial': ['femur']
    }
    forearm = {
        'extensor-digitorum-lateralis-thoracic': ['humerus'],
        'abductor-digiti-I-longus': ['ulna'], 'ulnaris-lateralis': ['humerus'],
        'flexor-carpi-radialis': ['humerus', 'radius'],
    }
    origins.update(forearm)
    assert len(report['junctions']) == 32
    heels = [band for band in report['junctions'].values() if 'heelPart' in band]
    assert len(heels) == 6 and all(0 <= band['rimGapMm'] <= .05 for band in heels)
    for side in 'LR':
        for name, bones in origins.items():
            suffix = '_candidate' if name in forearm else ''
            source = f'dog_muscular_{name}{suffix}_{side}'
            band = report['junctions'][source]
            assert band['status'] == 'Unconfirmed' and band['contourSegments'] >= 8
            assert all(110 < level < 230 for level in band['levelsMm'])
            for bone in bones:
                row = paths[f'origin_{name}-{bone}_{side}']
                assert row['from'] == source and row['to'] == f'dog_skeletal_{bone}_{side}'
                assert row['originRegion'] and row['landmarkMm'][1] > max(band['levelsMm'])
        radial = report['junctions'][f'dog_muscular_extensor-carpi-radialis_{side}']
        long, short = radial['levelsMm']
        assert 170 < long < 190 and 130 < short < 150
        digits = report['junctions'][f'dog_muscular_extensor-digitorum-communis_{side}']
        assert len(digits['levelsMm']) == len(digits['spreadsMm']) == 4
        fossa = paths[f'origin_extensor-digitorum-longus-femur_{side}']['landmarkMm']
        assert 74 < abs(fossa[0]) < 85 and 263 < fossa[1] < 275 and 202 < fossa[2] < 214
        paw = {
            'radial-extensor-MC-II': ('extensor-carpi-radialis', 'metacarpus'),
            'radial-extensor-MC-III': ('extensor-carpi-radialis', 'metacarpus'),
            'ulnar-flexor-accessory-carpal': ('flexor-carpi-ulnaris', 'carpus'),
            **{f'common-digital-extensor-{n}': ('extensor-digitorum-communis', 'phalanges-thoracic')
               for n in ['II', 'III', 'IV', 'V']},
        }
        for name, (muscle, bone) in paw.items():
            row = paths[f'paw_{name}_{side}']
            assert row['from'] == f'dog_muscular_{muscle}_{side}'
            assert row['to'] == f'dog_skeletal_{bone}_{side}'
            assert row['startMm'] is not None and row['endMm'] is not None
        def front(name):
            return paths[f'paw_{name}_{side}']

        for digit in ['III', 'IV', 'V']:
            lateral = front('lateral-digital-extensor-' + digit)
            assert lateral['from'] == f'dog_muscular_extensor-digitorum-lateralis-thoracic_candidate_{side}'
            assert lateral['to'] == f'paw_common-digital-extensor-{digit}_{side}'
            if digit != 'IV':
                assert lateral['startPath'] == f'paw_lateral-digital-extensor-IV_{side}'
        for branch, muscle, target in [
            ('abductor-MC-I', 'abductor-digiti-I-longus', 'metacarpus'),
            ('ulnaris-lateralis-MC-V', 'ulnaris-lateralis', 'metacarpus'),
            ('ulnaris-lateralis-accessory-carpal', 'ulnaris-lateralis', 'carpus'),
            ('radial-flexor-MC-II', 'flexor-carpi-radialis', 'metacarpus'),
            ('radial-flexor-MC-III', 'flexor-carpi-radialis', 'metacarpus'),
        ]:
            row = front(branch)
            assert row['from'] == f'dog_muscular_{muscle}_candidate_{side}'
            assert row['to'] == f'dog_skeletal_{target}_{side}'
        assert front('ulnaris-lateralis-accessory-carpal')['startPath'] == f'paw_ulnaris-lateralis-MC-V_{side}'
        assert front('radial-flexor-MC-II')['startPath'] == f'paw_radial-flexor-MC-III_{side}'
        x, y, z = front('abductor-MC-I')['landmarkMm']
        assert 60 < abs(x) < 66 and 69 < y < 75 and -183 < z < -173
        for digit in ['II', 'III']:
            flex = front('radial-flexor-MC-' + digit)['landmarkMm']
            ext = front('radial-extensor-MC-' + digit)['landmarkMm']
            assert flex[2] > ext[2] + 3
        a, b = [paths[f'paw_radial-extensor-MC-{n}_{side}']['landmarkMm'] for n in ['II', 'III']]
        assert abs(a[0]) + 3 < abs(b[0]) and all(63 < p[1] < 70 for p in [a, b])
        def hind(name):
            return paths[f'hind_{name}_{side}']

        for family, muscle in [('long-digital-extensor', 'extensor-digitorum-longus'),
                               ('deep-flexor', 'flexor-digitorum-profundus-pelvic_lateral'),
                               ('superficial-flexor', 'flexor-digitorum-superficialis-pelvic')]:
            for digit in ['II', 'III', 'IV', 'V']:
                row = hind(f'{family}-{digit}')
                assert row['from'] == f'dog_muscular_{muscle}_{side}'
                assert row['to'] == f'dog_skeletal_phalanges-pelvic_{side}'
                if digit != 'III':
                    assert row['startPath'] == f'hind_{family}-III_{side}'
        assert hind('superficial-flexor-III')['startPath'].endswith(f'flexor-wrap_candidate_{side}')
        assert hind('medial-deep-flexor')['to'] == f'hind_deep-flexor-III_{side}'
        assert hind('lateral-digital-extensor')['to'] == f'hind_long-digital-extensor-V_{side}'
        assert hind('cranial-tibial')['to'] == hind('fibularis-longus-plantar')['to'] == f'dog_skeletal_metatarsus_{side}'
        assert hind('fibularis-longus-tarsal')['to'] == f'dog_skeletal_tarsus_{side}'
        assert hind('fibularis-longus-tarsal')['startPath'] == f'hind_fibularis-longus-plantar_{side}'
        # The grouped fifth digit cannot distinguish P2 from P3 by component alone.
        for digit in ['II', 'III', 'IV', 'V']:
            ext, deep, shallow = [hind(f'{f}-{digit}')['landmarkMm']
                                  for f in ['long-digital-extensor', 'deep-flexor', 'superficial-flexor']]
            assert ext[1] > deep[1] + 4 and shallow[2] > max(ext[2], deep[2]) + 4
        for muscle in ['biceps-brachii', 'brachialis']:
            for branch, bone in [('radial', 'radius'), ('ulnar', 'ulna')]:
                r = paths[f'flexors_{muscle}-{branch}_{side}']
                assert r['from'] == f'dog_muscular_{muscle}_{side}'
                assert r['to'] == f'dog_skeletal_{bone}_{side}'
        for tendon, bone in [('triceps_common-triceps-tendon', 'ulna'),
                             ('quadriceps_quadriceps-tendon', 'patella'),
                             ('quadriceps_patellar-ligament', 'tibia')]:
            assert paths[f'{tendon}_{side}']['to'] == f'dog_skeletal_{bone}_{side}'
        assert paths[f'quadriceps_patellar-ligament_{side}']['from'] == f'dog_skeletal_patella_{side}'
        heel = [r for k, r in paths.items() if r['existing'] and k.endswith('_' + side)]
        assert len(heel) == 6 and all(r['to'] == f'dog_skeletal_tarsus_{side}' for r in heel)


def check_extrinsic(report):
    rows = report['extrinsic']
    assert len(rows) == 68
    for metric, count in [('startMm', 54), ('endMm', 60), ('joinMm', 8)]:
        values = [r[metric] for r in rows.values() if r[metric] is not None]
        assert len(values) == count and min(values) >= 0 and max(values) <= .05
    for key, row in rows.items():
        assert key.endswith('_' + row['side']) and row['samplesPerEnd'] == 33
        assert row['status'] == 'Unconfirmed' and not row['flags'] and not row['crossings'], key
        assert row['minAreaMm2'] > 0 and all(math.isfinite(x) for x in row['start'] + row['end'])
        assert (row['from'] is None) == (row['startMm'] is None)
        assert (row['to'] is None) == (row['joinMm'] is not None)
        if key.startswith('Common iliopsoas tendon_'):
            assert not row['interfaces'] and 13 < row['lengthMm'] < 14
        else:
            assert len(row['interfaces']) == 2
            for band in row['interfaces']:
                assert band['status'] == 'Unconfirmed' and not band['flags'] and not band['crossings']
                assert band['minAreaMm2'] > 0 and band['contactFaces'] == 352
                assert 0 <= band['maxGapMm'] <= .05 and 0 <= band['traceGapMm'] <= .05
                lo, hi = band['rangeMm']
                assert 0 < lo < hi < row['lengthMm'] and 0 < band['depthMm'] < row['lengthMm']
        for end in ('from', 'to'):
            bone = row[end]
            if bone and bone.endswith(('_L', '_R')):
                assert bone.endswith(key[-2:])
        if row['group'] in ('deep', 'superficial'):
            assert row['to'] == 'dog_skeletal_humerus' + key[-2:] and row['end'][1] > 295
    for side in 'LR':
        def part(name):
            return rows[f'{name}_{side}']

        assert part('Superficial gluteal')['interfaces'][1]['method'] == 'Greater trochanter level'
        assert part('Latissimus dorsi')['interfaces'][1]['kind'] == 'Flat tendon'
        for name in ('Psoas major', 'Iliacus'):
            assert part(name)['peer'] == 'Common iliopsoas tendon_' + side
        for name in ('mastoid', 'cervical'):
            assert part('Cleidocephalicus · ' + name)['peer'] == 'Cleidobrachialis_' + side
        for i in range(1, 9):
            r = part(f'Serratus thoracis · rib {i}')
            assert r['from'] == f'dog_skeletal_ribs_{i}_{side}' and r['to'] == 'dog_skeletal_scapula_' + side
        for i in range(3, 8):
            assert part(f'Serratus cervicis · C{i}')['to'] == 'dog_skeletal_scapula_' + side
        for name in ('Psoas minor', 'Quadratus lumborum'):
            assert part(name)['to'] == 'dog_skeletal_os-coxae_' + side
        for name in ('Superficial gluteal', 'Piriformis', 'Common iliopsoas tendon'):
            assert part(name)['to'] == 'dog_skeletal_femur_' + side
        assert abs(part('Common iliopsoas tendon')['end'][0]) < 50
        assert part('Superficial gluteal')['end'][1] < part('Piriformis')['end'][1]


def inject(route):
    response = route.fetch()
    source = response.text()
    marker = '  return {open};'
    assert source.count(marker) == 1
    route.fulfill(response=response, body=source.replace(marker, suite + '\n' + marker))


if __name__ == '__main__':
    assert lower_bound(295) < .96 < lower_bound(296)
    suite = Path(__file__).with_suffix('.js').read_text()
    data = json.loads(Path(sys.argv[1]).read_text())
    assert len(data['cases']) == 300
    out = Path(sys.argv[2])
    out.mkdir(exist_ok=True)
    url = os.getenv('ATLAS_URL', 'http://127.0.0.1:3847/')
    errors = []
    with sync_playwright() as pw:
        browser = pw.chromium.launch(executable_path=os.getenv('CHROMIUM'),
                                     args=['--enable-unsafe-swiftshader'])
        page = browser.new_page(viewport={'width': 1200, 'height': 820})
        page.context.grant_permissions(['local-network-access'], origin=url)
        page.set_default_timeout(90000)
        page.on('pageerror', lambda exc: errors.append(str(exc)))
        page.on('console', lambda msg: print(msg.text, flush=True) if msg.text.startswith('QA ') else None)
        page.route(url, inject)
        page.goto(url, wait_until='domcontentloaded')
        page.click('#openLab')
        expect(page.locator('#lab')).to_be_visible(timeout=90000)
        inputs = sha256((Path(__file__).parents[1] / 'app.R').read_bytes())
        for layer in ('skeletal', 'muscular'):
            model = page.request.get(url + 'vet_osteology_model/' + layer + '.glb')
            assert model.ok
            inputs.update(model.body())
        result = page.evaluate('data=>window.testLab(data)', data)
        result['revision'] = inputs.hexdigest()
        for row in result['results']:
            row['lower'] = lower_bound(row['passed'])
        print('Maximum sampled skin error in metres', result['maxError'])
        (out / 'trials.json').write_text(json.dumps(result, indent=2))
        if '--sample-only' not in sys.argv:
            for mode in ['Fibers', 'Move', 'Dissect', 'Review']:
                page.click(f'[data-mode="{mode}"]')
                if mode == 'Move':
                    page.select_option('#joint', 'elbow_L')
                    page.locator('#bend').press('Home')
                    expect(page.locator('#angle')).to_have_text('-100°')
                    page.click('#rest')
                    expect(page.locator('#angle')).to_have_text('0°')
                    page.select_option('#gait', 'Trot')
                    page.click('#play')
                    page.wait_for_function("document.getElementById('angle').textContent!=='0°'")
                    page.click('#play')
                else:
                    page.select_option('#labPick', 'dog_muscular_gastrocnemius_medial_L')
                if mode == 'Dissect':
                    page.click('#labRestore')
                    page.select_option('#labPlane', 'x')
                page.screenshot(path=out / f'{mode}.png')
            # Exercise the private file picker with a synthetic, two-image archive.
            page.click('#photoTool summary')
            photo = page.locator('#labPhoto')
            with io.BytesIO() as buf:
                with zipfile.ZipFile(buf, 'w', zipfile.ZIP_DEFLATED) as archive:
                    archive.writestr('word/media/image10.png', page.screenshot())
                    archive.writestr('word/media/image2.png', page.locator('#labFrame').screenshot())
                    archive.writestr('word/document.xml', '<ignored/>')
                for ext in ['docx', 'zip']:
                    with page.expect_file_chooser() as chooser:
                        page.click('#choosePhoto')
                    chooser.value.set_files(dict(name=f'test.{ext}', mimeType='application/zip', buffer=buf.getvalue()))
                    expect(page.locator('#photoList option')).to_have_count(2)
                    expect(page.locator('#photoList')).to_have_value('word/media/image2.png')
                    page.wait_for_function("document.getElementById('labPhoto').naturalWidth>0")
                    page.select_option('#photoList', 'word/media/image10.png')
                    page.wait_for_function("document.getElementById('labPhoto').naturalWidth===1200")
                    page.click('#clearPhoto')
                    assert not photo.get_attribute('src')
            page.click('#photoTool summary')
            page.click('#scan')
            expect(page.locator('#saveScan')).to_be_enabled(timeout=300000)
            with page.expect_download() as download:
                page.click('#saveScan')
            download.value.save_as(out / 'review.json')
            report = json.loads((out / 'review.json').read_text())
            assert len(report['rows']) == 264 and not report['missing']
            print(page.inner_text('#scanState'))
            check_attachments(report)
            check_extrinsic(report)
            fault = page.evaluate('window.testWrongToe()')
            (out / 'wrong-toe.json').write_text(json.dumps(fault, indent=2))
            page.select_option('#attachments', 'flexors_L')
            expect(page.locator('#labReport')).to_contain_text('Biceps brachii ulnar')
            page.select_option('#slip', 'flexors_brachialis-ulnar_L')
            expect(page.locator('#labReport')).not_to_contain_text('Biceps')
            page.set_viewport_size({'width': 390, 'height': 812})
            assert page.locator('#lab').evaluate('e=>e.scrollWidth<=e.clientWidth')
            page.click('#labClose')
            page.click('#openLab')
            expect(page.locator('#saveScan')).to_be_disabled()
            page.click('[data-mode="Dissect"]')
            page.click('#labCT')
            expect(page.locator('#compareLabels strong')).to_have_count(3, timeout=660000)
        browser.close()
    assert not errors, errors
    assert len(result['results']) == 6
    if any(r['lower'] < .96 for r in result['results']):
        raise SystemExit('Software threshold not met')
