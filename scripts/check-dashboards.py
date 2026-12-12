#!/usr/bin/env python3
"""Static check: every dashboard component must read a Summary or Matrix report that has at least one grouping.
A tabular source (or a summary with no grouping) shows an error or "No data" tile in a real browser.
Usage: check-dashboards.py [metadata dir]      check the repo (default force-app/main/default)
       check-dashboards.py --self-test         prove the check fails for a tabular source and for no grouping
"""
import os, sys, tempfile, xml.etree.ElementTree as ET

NS = '{http://soap.sforce.com/2006/04/metadata}'


def report_path(root, ref):
    folder, name = ref.split('/', 1)
    return os.path.join(root, 'reports', folder, name + '.report-meta.xml')


def problems(root):
    found = []
    ddir = os.path.join(root, 'dashboards')
    for folder, _, files in os.walk(ddir):
        for f in sorted(files):
            if not f.endswith('.dashboard-meta.xml'):
                continue
            tree = ET.parse(os.path.join(folder, f))
            for comp in tree.iter(NS + 'dashboardComponent'):
                title = (comp.findtext(NS + 'title') or '(no title)')
                ref = comp.findtext(NS + 'report')
                where = f"{f}: component '{title}'"
                if not ref:
                    found.append(f"{where} has no source report")
                    continue
                path = report_path(root, ref)
                if not os.path.exists(path):
                    found.append(f"{where} points at {ref}, which is not in the repo")
                    continue
                rep = ET.parse(path).getroot()
                fmt = rep.findtext(NS + 'format')
                if fmt not in ('Summary', 'Matrix'):
                    found.append(f"{where} reads {ref}, a {fmt} report; use Summary or Matrix")
                elif rep.find(NS + 'groupingsDown') is None and rep.find(NS + 'groupingsAcross') is None:
                    found.append(f"{where} reads {ref}, which has no grouping")
    return found


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w') as fh:
        fh.write(text)


def self_test():
    head = '<?xml version="1.0" encoding="UTF-8"?>\n<Report xmlns="http://soap.sforce.com/2006/04/metadata">'
    dash = ('<?xml version="1.0" encoding="UTF-8"?>\n<Dashboard xmlns="http://soap.sforce.com/2006/04/metadata"><dashboardGridLayout>'
            '<dashboardGridComponents><dashboardComponent><componentType>Gauge</componentType><report>F/%s</report><title>t</title>'
            '</dashboardComponent></dashboardGridComponents></dashboardGridLayout></Dashboard>')
    cases = {
        'tabular': (head + '<format>Tabular</format></Report>', True),
        'ungrouped': (head + '<format>Summary</format></Report>', True),
        'summary': (head + '<format>Summary</format><groupingsDown><field>X</field></groupingsDown></Report>', False),
        'matrix': (head + '<format>Matrix</format><groupingsAcross><field>X</field></groupingsAcross></Report>', False),
    }
    ok = True
    for name, (xml, should_fail) in cases.items():
        with tempfile.TemporaryDirectory() as tmp:
            write(os.path.join(tmp, 'reports', 'F', name + '.report-meta.xml'), xml)
            write(os.path.join(tmp, 'dashboards', 'F', 'D.dashboard-meta.xml'), dash % name)
            failed = bool(problems(tmp))
            if failed != should_fail:
                print(f"self-test FAILED for {name}: expected {'a failure' if should_fail else 'a pass'}")
                ok = False
    print('dashboard check self-test passed' if ok else 'dashboard check self-test FAILED')
    return 0 if ok else 1


if __name__ == '__main__':
    if len(sys.argv) > 1 and sys.argv[1] == '--self-test':
        sys.exit(self_test())
    base = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'force-app', 'main', 'default')
    bad = problems(base)
    for line in bad:
        print('DASHBOARD CHECK FAILED: ' + line)
    if bad:
        sys.exit(1)
    print('dashboard check passed: every component reads a grouped Summary or Matrix report')
