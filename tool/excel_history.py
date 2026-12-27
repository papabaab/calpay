#!/usr/bin/env python3
"""Reads the owner's Excel budget and writes one line per month and item.

    python3 tool/excel_history.py Expenses.xlsx history.json

The result holds real amounts: keep it out of this folder. It is the input of
tool/import_history.dart. Standard library only.
"""
import json
import re
import sys
import xml.etree.ElementTree as ET
import zipfile

M = '{http://schemas.openxmlformats.org/spreadsheetml/2006/main}'
RID = '{http://schemas.openxmlformats.org/officeDocument/2006/relationships}id'
# The sheets mix English and French.
MONTHS = {
    name: number
    for number, names in enumerate(
        ['january janvier', 'february février', 'march mars', 'april', 'may',
         'june', 'july', 'august', 'september septembre', 'october',
         'november novembre', 'december'], 1)
    for name in names.split()
}


def sheets(path):
    """Yields (name, {cell: (value, formula)})."""
    with zipfile.ZipFile(path) as z:
        read = lambda name: ET.fromstring(z.read(name))
        shared = [''.join(t.text or '' for t in item.iter(M + 't'))
                  for item in read('xl/sharedStrings.xml')]
        targets = {r.get('Id'): r.get('Target')
                   for r in read('xl/_rels/workbook.xml.rels')}
        for sheet in read('xl/workbook.xml').find(M + 'sheets'):
            target = targets[sheet.get(RID)]
            part = target[1:] if target.startswith('/') else 'xl/' + target
            cells = {}
            for c in read(part).iter(M + 'c'):
                value, formula = c.find(M + 'v'), c.find(M + 'f')
                if value is None:
                    continue
                kind = c.get('t')
                cells[c.get('r')] = (
                    shared[int(value.text)] if kind == 's'
                    else float(value.text) if kind in (None, 'n')
                    else value.text,
                    formula.text if formula is not None else None)
            yield sheet.get('name'), cells


def month_lines(name, cells):
    word, year = name.lower().split()
    month = f'{year}-{MONTHS[word]:02}'
    lines = []
    for row in range(18, 40):
        item = cells.get(f'E{row}', ('', None))[0].strip()
        amount, formula = cells.get(f'F{row}', (0, None))
        if not amount:
            continue
        if not item or amount != int(amount):
            sys.exit(f'{name}, row {row}: cannot be read')
        lines.append({'month': month, 'item': item, 'amount': int(amount),
                      'detail': formula or str(int(amount))})
    total = sum(line['amount'] for line in lines)
    if total != cells['F9'][0]:
        sys.exit(f'{name}: {total} read, {cells["F9"][0]} in the sheet')
    return lines


def main():
    source, target = sys.argv[1:]
    lines, months = [], 0
    for name, cells in sheets(source):
        if name == 'Chart Data':
            continue
        lines += month_lines(name, cells)
        months += 1
    lines.sort(key=lambda line: line['month'])
    if months != len({line['month'] for line in lines}):
        sys.exit('A month is empty or there twice')
    with open(target, 'w') as f:
        json.dump(lines, f, ensure_ascii=False, indent=1)
    print(f'{months} months, {len(lines)} lines, '
          f'{sum(line["amount"] for line in lines)} FCFA')


if __name__ == '__main__':
    main()
