"""Cross-view checks against a running Shiny app, without injecting app code."""
import io
import os
from pathlib import Path

from PIL import Image
from playwright.sync_api import expect, sync_playwright


url = os.getenv('ATLAS_URL', 'http://127.0.0.1:3847/')
out = Path(os.getenv('CAPTURES', '../integration-captures'))
out.mkdir(exist_ok=True)
expect.set_options(timeout=90000)


def mode(name):
    page.click(f'[data-mode="{name}"]')
    expect(page.locator('#lab' + name)).to_be_visible()


def capture(name, selector='#labPlot canvas'):
    # Check rendered pixels as well as the controls and captions.
    data = page.locator(selector).screenshot(path=out / (name + '.png'))
    image = Image.open(io.BytesIO(data)).convert('L')
    assert sum(image.histogram()[:205]) > 500, name


def select_atlas(layer, key):
    page.click(f'[data-layer="{layer}"]')
    page.select_option('#structure', layer + '|' + key)
    page.click('#openLab')
    expect(page.locator('#lab')).to_be_visible()


def unavailable(route):
    route.fulfill(status=503, body='Deliberate test failure')


with sync_playwright() as pw:
    browser = pw.chromium.launch(executable_path=os.getenv('CHROMIUM'),
                                 args=['--enable-unsafe-swiftshader'])
    page = browser.new_page(viewport={'width': 1120, 'height': 800})
    page.set_default_timeout(90000)
    page.context.grant_permissions(['local-network-access'], origin=url)
    errors, requests = [], []
    page.on('pageerror', lambda exc: errors.append(str(exc)))
    page.on('request', lambda req: requests.append(req.url))
    page.goto(url)
    expect(page.locator('#categories label')).to_have_count(2)
    expect(page.locator('#categories')).to_contain_text('Sesamoid bones')
    assert page.evaluate('Object.keys(window.vetAvailable)') == ['muscular']
    pick = page.locator('#labPick')
    page.click('#openTendons')
    expect(page.locator('#labExtrinsic')).to_be_visible()
    expect(page.locator('#extraMuscle')).to_have_value('latissimus')
    expect(page.locator('#extraTrace')).to_be_checked()
    expect(page.locator('#extraDetail')).to_contain_text('Flat tendon')
    capture('latissimus-direct')
    page.click('#extraHind')
    expect(page.locator('#extraPart')).to_have_value('Psoas major')
    expect(page.locator('#extraDetail')).to_contain_text('Shared iliopsoas tendon')
    capture('iliopsoas-direct')
    page.select_option('#extraSide', 'R')
    page.select_option('#extraTissue', 'tendon')
    page.click('#extraFore')
    expect(page.locator('#extraSide')).to_have_value('R')
    expect(page.locator('#extraTissue')).to_have_value('intact')
    expect(page.locator('#extraShape')).to_be_visible()
    page.click('#labClose')
    print('Direct forelimb and hindlimb junction views passed')
    group = 'dog_muscular_gastrocnemius_R'
    head = 'dog_muscular_gastrocnemius_lateral_R'
    select_atlas('muscular', group)
    expect(pick).to_have_value('dog_muscular_gastrocnemius_medial_R')
    pick.select_option(head)
    mode('Fibers')
    expect(pick).to_have_value(head)
    capture('right-calf')
    mode('Study')
    expect(page.locator('#fields')).to_contain_text('Lateral femoral')
    page.click('#askQuiz')
    expect(page.locator('#reading')).to_be_hidden()
    pick.select_option('dog_muscular_biceps-brachii_L')
    expect(page.locator('#exam')).to_be_hidden()
    expect(page.locator('#fields')).to_contain_text('Supraglenoid')
    print('Atlas → Fibers → Study passed')

    mode('Extrinsic')
    expect(page.locator('#labChoice')).to_be_hidden()
    for side in 'LR':
        page.select_option('#extraSide', side)
        page.select_option('#extraRegion', 'fore')
        for muscle, part, origin in [('latissimus', '', 'Thoracolumbar fascia'),
                                     ('trapezius', 'Trapezius · thoracic', 'Supraspinous ligament'),
                                     ('rhomboid', 'Rhomboideus cervicis', 'Neck raphe')]:
            page.select_option('#extraMuscle', muscle)
            if part:
                page.select_option('#extraPart', part)
            expect(page.locator('#extraRoute')).to_contain_text(origin + ' → ')
        page.click('#extraDistal')
        expect(page.locator('#extraDetail')).to_contain_text('Direct attachment')
        for region, muscle, part, count in [('fore', 'serratus', 'Serratus thoracis · rib 8', 14),
                                            ('hind', 'iliopsoas', 'Common iliopsoas tendon', 4)]:
            page.select_option('#extraRegion', region)
            page.select_option('#extraMuscle', muscle)
            expect(page.locator('#extraPart option')).to_have_count(count)
            page.select_option('#extraPart', part)
            expect(page.locator('#labCaption')).to_contain_text(part)
            expect(page.locator('#extraRoute')).to_be_visible()
            page.select_option('#extraBones', 'auto' if muscle == 'serratus' else 'off')
            if muscle == 'iliopsoas':
                expect(page.locator('#extraZoom')).to_be_hidden()
                expect(page.locator('#extraDetail')).to_contain_text('Free tendon')
                page.select_option('#extraPart', 'Psoas major')
            page.check('#extraTrace')
            page.click('#extraProximal')
            page.click('#extraDistal')
            expect(page.locator('#extraDetail')).to_contain_text('mm')
            expect(page.locator('#extraFascia')).to_have_count(0)
            views = []
            for layer in ['intact', 'inside', 'tendon', 'belly']:
                page.select_option('#extraTissue', layer)
                name = f'{muscle}-{side}-{layer}'
                capture(name)
                views.append((out / (name + '.png')).read_bytes())
            assert len(set(views)) == 4
            page.select_option('#extraTissue', 'intact')
            page.select_option('#extraBones', 'ends')
            page.click('#extraOrigin')
            page.click('#extraInsertion')
            page.click('#labFrame')
            page.uncheck('#extraTrace')
    mode('Study')
    expect(pick).to_have_value('dog_muscular_biceps-brachii_L')
    print('Bilateral extrinsic selection, rendering, zoom and return passed')

    # Recover from an unavailable rig without losing access to the atlas.
    page.route('**/dog-*.zip', unavailable, times=1)
    mode('Move')
    expect(page.locator('#rigStatus')).to_contain_text('Movement unavailable')
    mode('Review')
    expect(pick).to_have_value('dog_muscular_biceps-brachii_L')
    for region, count in [('flexors', 4), ('triceps', 4), ('quadriceps', 6), ('heel', 6), ('paw', 15), ('hind', 17)]:
        for side in ['R', 'L']:
            page.select_option('#attachments', f'{region}_{side}')
            expect(page.locator('#slip option')).to_have_count(count + 1)
            expect(page.locator('#showLinks')).to_be_checked()
            page.select_option('#slip', index=count)
            assert pick.input_value().endswith('_' + side)
            if region == 'paw':
                page.select_option('#slip', f'paw_abductor-MC-I_{side}')
                expect(page.locator('#attachmentDetail')).to_contain_text('base of metacarpal I')
                page.click('#focusFoot')
                capture('dewclaw-' + side)
                page.select_option('#slip', f'paw_lateral-digital-extensor-IV_{side}')
                expect(page.locator('#attachmentDetail')).to_contain_text('joins')
                page.select_option('#slip', f'paw_common-digital-extensor-V_{side}')
                page.click('#focusFoot')
                capture('digit-v-' + side)
                page.click('#labFrame')
            if region == 'hind':
                page.select_option('#slip', f'hind_superficial-flexor-V_{side}')
                expect(page.locator('#hindFace')).to_have_value('plantar')
                expect(page.locator('#attachmentDetail')).to_contain_text('middle phalanx region')
                page.click('#focusFoot')
                capture('hind-plantar-v-' + side)
                page.select_option('#hindFace', 'dorsal')
                page.select_option('#slip', f'hind_long-digital-extensor-II_{side}')
                expect(page.locator('#attachmentDetail')).to_contain_text('distal phalanx')
                capture('hind-dorsal-' + side)
            page.uncheck('#showLinks')
            expect(page.locator('#labCaption')).to_contain_text('Original surfaces')
            page.check('#showLinks')
            expect(page.locator('#labCaption')).to_contain_text('Estimated')
    pick.select_option('dog_muscular_extensor-digitorum-communis_L')
    expect(page.locator('#attachments')).to_have_value('paw_L')
    expect(page.locator('#slip')).to_have_value('paw_common-digital-extensor-II_L')
    page.click('#focusBand')
    expect(page.locator('#attachments')).to_have_value('rootsFore_L')
    for region, count in [('rootsFore', 9), ('rootsHind', 11)]:
        for side in 'LR':
            page.select_option('#attachments', region + '_' + side)
            expect(page.locator('#slip option')).to_have_count(count)
            page.click('#focusBand')
            capture('junction-' + region + side)
            page.uncheck('#showBoundary')
            page.click('#focusFoot')
            capture('origin-' + region + side)
            page.check('#showBoundary')
            page.uncheck('#showLinks')
            expect(page.locator('#labCaption')).to_contain_text('Original surfaces')
            page.check('#showLinks')
    page.select_option('#attachments', '')
    expect(page.locator('#attachmentPanel')).to_be_hidden()
    page.select_option('#attachments', 'flexors_L')
    page.select_option('#slip', 'flexors_biceps-brachii-ulnar_L')
    expect(pick).to_have_value('dog_muscular_biceps-brachii_L')
    capture('ulnar-attachment')
    mode('Move')
    expect(page.locator('#attachments')).to_have_value('')
    expect(page.locator('#attachmentPanel')).to_be_hidden()
    print('All sixteen attachment views and overlay cleanup passed')
    expect(page.locator('#joint')).to_have_value('elbow_L', timeout=180000)
    page.click('#focusJoint')
    page.locator('#bend').press('Home')
    expect(page.locator('#angle')).to_have_text('-100°')
    capture('elbow')
    mode('Dissect')
    pick.select_option(head)
    mode('Move')
    expect(page.locator('#joint')).to_have_value('ankle_R')
    expect(page.locator('#angle')).to_have_text('0°')
    page.click('#play')
    expect(page.locator('#angle')).not_to_have_text('0°')
    mode('Dissect')
    expect(page.locator('#play')).to_have_text('Play')
    expect(pick).to_have_value(head)
    print('Movement failure, retry, laterality and pause passed')

    page.click('#labHide')
    page.select_option('#labPlane', 'x')
    page.locator('#labSlice').press('ArrowRight')
    page.locator('#labAlpha').press('ArrowLeft')
    page.click('#photoTool summary')
    with page.expect_file_chooser() as chooser:
        page.click('#choosePhoto')
    chooser.value.set_files(out / 'right-calf.png')
    photo = page.locator('#labPhoto')
    expect(photo).to_be_visible()
    photo_url = photo.get_attribute('src')
    assert photo_url.startswith('blob:')
    capture('section')

    # A failed CT request must not leave stale geometry or discard the dissection.
    page.route('**/MedialGastroc.stl', unavailable, times=1)
    page.click('#labCT')
    expect(page.locator('#compareNote')).to_contain_text('Comparison unavailable')
    expect(page.locator('#compareLabels strong')).to_have_count(0)
    page.keyboard.press('Escape')
    expect(page.locator('#labDissect')).to_be_visible()
    page.set_viewport_size({'width': 390, 'height': 844})
    for attempt in range(2):
        page.click('#labCT')
        expect(page.locator('#compareLabels strong')).to_have_count(3, timeout=660000)
        expect(page.locator('#compareSide')).to_have_value('L')
        expect(page.locator('#closeComparison')).to_have_text('Return to dissection')
        if not attempt:
            capture('ct-mobile', '#comparePlot canvas')
            calls = len(requests)
            page.select_option('#compareSide', 'R')
            expect(page.locator('#compareLabels strong')).to_have_count(2)
        else:
            assert not any(u.endswith('.stl') for u in requests[calls:]), 'CT fetched again'
        page.click('#closeComparison')
        expect(page.locator('#labDissect')).to_be_visible()
        expect(photo).to_have_attribute('src', photo_url)
        expect(pick).to_have_value(head)
        expect(page.locator('#labCaption')).to_contain_text('1 removed')
        for control, value in [('labPlane', 'x'), ('labSlice', '51'), ('labAlpha', '99')]:
            expect(page.locator('#' + control)).to_have_value(value)
    page.click('#labUndo')
    expect(page.locator('#labCaption')).to_contain_text('0 removed')
    page.keyboard.press('Escape')
    expect(page.locator('#lab')).to_be_hidden()
    expect(photo).not_to_have_attribute('src', photo_url)
    expect(page.locator('#structure')).to_have_value('muscular|' + group)
    print('Dissect → CT failure, retry, mobile return and image cleanup passed')

    page.set_viewport_size({'width': 1120, 'height': 800})
    page.click('#openComparison')
    expect(page.locator('#closeComparison')).to_have_text('Return to atlas')
    page.select_option('#comparePart', 'body')
    expect(page.locator('#compareLabels span')).to_have_text(['230 surfaces', '425 surfaces'])
    page.click('#closeComparison')
    select_atlas('skeletal', 'dog_skeletal_femur_R')
    expect(pick).to_have_value('dog_skeletal_femur_R')
    capture('femur')
    page.click('#labClose')
    page.click('[data-layer="muscular"]')
    page.check('#sourceReview')
    page.select_option('#sourcePart', 'gl')
    page.select_option('#sourceSide', 'L')
    page.click('#openLab')
    expect(pick).to_have_value('dog_muscular_gastrocnemius_lateral_L')
    page.click('#labClose')
    expect(page.locator('#sourceReview')).to_be_checked()
    capture('atlas-return', '#view canvas')
    assert not errors, errors
    print('Standalone comparison, skeleton and source review passed')
    browser.close()
