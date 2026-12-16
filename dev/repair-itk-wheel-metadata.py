"""Repair the exact malformed ITK 5.4.4.post1 Linux wheel tag.

The published cp311/abi3 manylinux_2_28_x86_64 wheel includes its package
name/version in the WHEEL Tag field, which prevents pip check from running.
No package code or dependency requirements are modified. Remove this workaround
when the ShapeWorks installer uses a corrected upstream wheel.
"""
import base64
import csv
import hashlib
import io
from importlib.metadata import distribution
from pathlib import Path
import sys


def repair(info):
    info = Path(info)
    wheel = info / 'WHEEL'
    record = info / 'RECORD'
    old = 'Tag: itk-5.4.4.post1-cp311-abi3-manylinux_2_28_x86_64'
    new = 'Tag: cp311-abi3-manylinux_2_28_x86_64'
    content = wheel.read_text()
    tags = [line for line in content.splitlines() if line.startswith('Tag:')]
    if tags == [new]:
        return False
    if tags != [old]:
        raise ValueError('Unexpected ITK wheel tag; refusing automatic repair')
    rows = list(csv.reader(io.StringIO(record.read_text())))
    matches = [row for row in rows if row[0] == info.name + '/WHEEL']
    if len(matches) != 1 or len(matches[0]) != 3:
        raise ValueError('Unexpected ITK RECORD; refusing automatic repair')
    data = content.replace(old, new).encode()
    digest = base64.urlsafe_b64encode(hashlib.sha256(data).digest()).decode().rstrip('=')
    matches[0][1:] = ['sha256=' + digest, str(len(data))]
    output = io.StringIO(newline='')
    csv.writer(output).writerows(rows)
    wheel.write_bytes(data)
    record.write_text(output.getvalue())
    return True


if __name__ == '__main__':
    dist = distribution('itk')
    if dist.version != '5.4.4.post1':
        raise SystemExit('Unexpected ITK version; refusing automatic repair')
    info = Path(dist.locate_file('itk-5.4.4.post1.dist-info')).resolve()
    if not info.is_relative_to(Path(sys.prefix).resolve()):
        raise SystemExit('ITK is outside this Python environment; refusing repair')
    print('ITK metadata repaired' if repair(info) else 'ITK metadata already corrected')
