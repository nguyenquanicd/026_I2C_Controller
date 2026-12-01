#!/usr/bin/env python3
"""Add the five dual-role tests to verification/tests.json and verification/logs/verilator/list.txt."""
import json

root = r'C:\HQuan\002_LEGACY\003_LEGACY_IPDesign\015_I2C\verification'
new = [
    ('tb_dual_master_legacy', 'basic', 'T_DUAL_MASTER_LEGACY'),
    ('tb_dual_self_addr', 'basic', 'T_DUAL_SELF_ADDR'),
    ('tb_dual_slave_then_master', 'basic', 'T_DUAL_SLAVE_THEN_MASTER'),
    ('tb_dual_burst_release', 'feature', 'T_DUAL_BURST_RELEASE'),
    ('tb_dual_burst_abort_release', 'feature', 'T_DUAL_BURST_ABORT_RELEASE'),
]
p = root + r'\tests.json'
d = json.load(open(p, encoding='utf-8'))
have = {t['name'] for t in d}
for n, k, m in new:
    if n not in have:
        d.append({'name': n, 'kind': k, 'tb': 'tests/tb_i2c.sv', 'tb_top': 'tb_i2c', 'defines': [m]})
json.dump(d, open(p, 'w', encoding='utf-8', newline='\n'), indent=1)
lp = root + r'\logs\verilator\list.txt'
lines = [l.strip() for l in open(lp, encoding='utf-8') if l.strip()]
names = {l.split()[0] for l in lines}
for n, k, m in new:
    if n not in names:
        lines.append('%s %s %s' % (n, k, m))
open(lp, 'w', encoding='utf-8', newline='\n').write('\n'.join(lines) + '\n')
print(len(d), 'tests,', len(lines), 'list lines')
