"""Count documented reviews, never infer a confirmation from mesh checks."""
import csv
from datetime import date
import json
import math
from pathlib import Path
import sys


def inventory(folder):
    scan = json.loads((folder / 'review.json').read_text())
    trials = json.loads((folder / 'trials.json').read_text())
    atlas = scan['rows']
    movement = trials['movementSurfaces']
    paths = scan['attachments']
    existing = {k for k, v in paths['rows'].items() if v['existing']}
    if (paths['errors'] or len(paths['rows']) != 118 or len(existing) != 12 or
            not existing.issubset(atlas) or any(v['manual'] for v in paths['rows'].values())):
        raise ValueError('Expected all 118 paths with the default landmarks.')
    if (scan['missing'] or len(atlas) != 256 or len(set(movement)) != 425 or
            len(movement) != 425 or sum(k.startswith('dog_muscular_') for k in atlas) != 141):
        raise ValueError('Inventory changed. Review the denominator before continuing.')
    for name, data in atlas.items():
        yield ('Atlas', name, data['source'], ' | '.join(data['flags']))
    for name, data in paths['rows'].items():
        if name not in existing:
            yield ('Attachments', name, 'Generated', ' | '.join(data['flags']))
    junctions = scan['junctions']
    owners = {row['from'] for name, row in paths['rows'].items() if name.startswith('origin_')}
    if len(junctions) != 24 or set(junctions) != owners or not owners.issubset(atlas):
        raise ValueError('Expected 24 junctions paired with their origins.')
    for name, row in junctions.items():
        yield ('Junctions', name, row['method'], '')
    parts = scan['extrinsic']
    if len(parts) != 68 or any(len([k for k in parts if k.endswith('_' + side)]) != 34 for side in 'LR'):
        raise ValueError('Expected 34 extrinsic and related parts per side.')
    for name, row in parts.items():
        yield ('Extrinsic', name, row['group'], ' | '.join(row['flags']))
        expected = 0 if name.startswith('Common iliopsoas tendon_') else 2
        if len(row['interfaces']) != expected:
            raise ValueError('Missing or unexpected interface for ' + name)
        for end, band in zip(('start', 'end'), row['interfaces']):
            yield ('Interfaces', name + ' / ' + end, band['kind'], ' | '.join(band['flags']))
    for name in movement:
        yield ('Movement', name, 'MusculoskeletalDog', '')


def confirmed(rows, revision):
    seen = set()
    for row in rows:
        key = (row['view'], row['surface'])
        if key in seen or row['revision'] != revision:
            raise ValueError('Duplicate or outdated record for ' + str(key))
        seen.add(key)
        if row['decision'] == 'confirmed':
            if (row['independent'] != 'yes' or
                    not all(row[k].strip() for k in ('evidence', 'reviewer', 'landmarks', 'date'))):
                raise ValueError('Incomplete confirmation for ' + str(key))
            day = date.fromisoformat(row['date'])
            if day.isoformat() != row['date']:
                raise ValueError('Use YYYY-MM-DD for ' + str(key))
            yield key


def read_assessments(path, revision, ids):
    """Check the private Assess export against this run without altering any files."""
    data = json.loads(Path(path).read_text(encoding='utf-8'))
    if data.get('revision') != revision or not isinstance(data.get('entries'), list):
        raise ValueError('Outdated or invalid assessment file.')
    rows = data['entries']
    for row in rows:
        key = (row['view'], row['surface'])
        if key not in ids or row.get('decision') not in ('visual', 'correction', 'confirmed'):
            raise ValueError('Unknown entry or decision for ' + str(key))
        row['revision'] = revision
    return set(confirmed(rows, revision))


if __name__ == '__main__':
    folder = Path(sys.argv[1])
    revision = json.loads((folder / 'trials.json').read_text())['revision']
    entries = list(inventory(folder))
    if len(sys.argv) > 3:
        raise SystemExit('Usage: confirmation.py QA_DIRECTORY [ASSESSMENT.json]')
    all_ids = {(view, name) for view, name, *_ in entries}
    path = folder / 'confirmations.csv'
    if len(sys.argv) == 3:
        reviewed = read_assessments(sys.argv[2], revision, all_ids)
    else:
        if not path.exists():
            with path.open('x', newline='') as f:
                writer = csv.writer(f)
                writer.writerow(['revision', 'view', 'surface', 'origin', 'review_flags', 'decision',
                                 'independent', 'evidence', 'landmarks', 'reviewer', 'date'])
                for data in entries:
                    writer.writerow([revision, *data, 'pending', '', '', '', '', ''])
        with path.open(newline='') as f:
            reviewed = set(confirmed(csv.DictReader(f), revision))
        if reviewed - all_ids:
            raise ValueError('Unexpected structure')
    ok = True
    for group in ['Atlas', 'Attachments', 'Junctions', 'Extrinsic', 'Interfaces', 'Movement']:
        ids = {k for k in all_ids if k[0] == group}
        count = len(reviewed & ids)
        need = math.ceil(.96 * len(ids))
        print(f'{group} {count}/{len(ids)} independently confirmed, {need} required')
        ok &= count >= need
    if not ok:
        raise SystemExit('Hold main for independent review')
