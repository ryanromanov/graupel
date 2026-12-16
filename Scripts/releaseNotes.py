#!/usr/bin/env python3
"""Turns one version's CHANGELOG.md section into HTML.

    python3 Scripts/releaseNotes.py 0.4.0 < CHANGELOG.md
        prints it as a fragment, for the update window
    python3 Scripts/releaseNotes.py --help-page 0.4.0 < CHANGELOG.md
        adds it to Help's Release notes page, or replaces the version's entry there

The section is the text between the version's heading and the next version's heading.
For the Help page, the heading must have the release date, as in "0.4.0 (2026-11-06)".
Only what CHANGELOG.md uses is handled: "### " headings, "- " items whose text may
continue on indented lines, `code`, and plain paragraphs.
"""

import html
import os
import re
import sys

HELP_PAGE = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'Graupel', 'Resources', 'Graupel.help',
                         'Contents', 'Resources', 'en.lproj', 'pgs', 'releasenotes.html')


def section(lines, version):
    """Returns the lines of the version's section and the text in its heading's parentheses."""
    start = None
    for i, line in enumerate(lines):
        match = re.match(rf'^{re.escape(version)} \((.*)\)', line)
        if match:
            start = i + 2  # skip the heading and its underline
            date = match.group(1)
        elif start is not None and re.match(r'^\d+\.\d+\.\d+ \(', line):
            return lines[start:i], date
    if start is None:
        sys.exit(f'error: CHANGELOG.md has no section for {version}')
    return lines[start:], date


def inline(text):
    return re.sub(r'`([^`]+)`', r'<code>\1</code>', html.escape(text, quote=False))


def render(lines):
    out = []
    item = None
    in_list = False

    def flush():
        nonlocal item
        if item is not None:
            out.append(f'<li>{inline(item)}</li>')
            item = None

    for line in lines:
        if line.startswith('- '):
            flush()
            if not in_list:
                out.append('<ul>')
                in_list = True
            item = line[2:].strip()
        elif item is not None and line.startswith('  ') and line.strip():
            item += ' ' + line.strip()
        else:
            flush()
            if in_list:
                out.append('</ul>')
                in_list = False
            if line.startswith('### '):
                out.append(f'<h3>{inline(line[4:].strip())}</h3>')
            elif line.strip():
                out.append(f'<p>{inline(line.strip())}</p>')
    flush()
    if in_list:
        out.append('</ul>')
    return '\n'.join(out)


def items(lines):
    """Splits a section into (heading, [('li' or 'p', text)]) groups."""
    groups = []
    item = None

    def flush():
        nonlocal item
        if item is not None:
            groups[-1][1].append(('li', item))
            item = None

    for line in lines:
        if line.startswith('### '):
            flush()
            groups.append((line[4:].strip(), []))
        elif line.startswith('- '):
            flush()
            if not groups:
                groups.append((None, []))
            item = line[2:].strip()
        elif item is not None and line.startswith('  ') and line.strip():
            item += ' ' + line.strip()
        else:
            flush()
            if line.strip():
                if not groups:
                    groups.append((None, []))
                groups[-1][1].append(('p', line.strip()))
    flush()
    return groups


def help_article(version, date, lines):
    """Returns the version's entry for Help's Release notes page."""
    out = ['<article headingoffset="1">', '\t<header>', f'\t\t<h1>Graupel {version}</h1>',
           f'\t\t<p>released {date}</p>', '\t</header>']
    for heading, entries in items(lines):
        out += ['', '\t<section>']
        if heading:
            out += [f'\t\t<h2>{inline(heading[0] + heading[1:].lower())}</h2>', '']
        in_list = False
        for kind, text in entries:
            if kind == 'li' and not in_list:
                out.append('\t\t<ul>')
                in_list = True
            elif kind == 'p' and in_list:
                out.append('\t\t</ul>')
                in_list = False
            out.append(f'\t\t\t<li>{inline(text)}</li>' if kind == 'li' else f'\t\t<p>{inline(text)}</p>')
        if in_list:
            out.append('\t\t</ul>')
        out.append('\t</section>')
    out.append('</article>')
    return '\n'.join(out)


def add_to_help_page(version, date, lines):
    if not re.fullmatch(r'\d{4}-\d{2}-\d{2}', date):
        sys.exit(f'error: give {version} its release date in CHANGELOG.md first, not "{date}"')
    with open(HELP_PAGE, encoding='utf-8') as file:
        page = file.read()
    article = help_article(version, date, lines)
    existing = re.search(rf'<article headingoffset="1">\n\t<header>\n\t\t<h1>Graupel {re.escape(version)}</h1>.*?</article>',
                         page, re.DOTALL)
    if existing:
        page = page[:existing.start()] + article + page[existing.end():]
    else:
        first = page.find('<article ')
        if first < 0:
            sys.exit('error: the Release notes page has no entries to add to')
        page = page[:first] + article + '\n\n\n' + page[first:]
    with open(HELP_PAGE, 'w', encoding='utf-8') as file:
        file.write(page)


if __name__ == '__main__':
    args = sys.argv[1:]
    to_help = args[:1] == ['--help-page']
    if to_help:
        args = args[1:]
    if len(args) != 1:
        sys.exit('usage: releaseNotes.py [--help-page] <version> < CHANGELOG.md')
    lines, date = section(sys.stdin.read().splitlines(), args[0])
    if to_help:
        add_to_help_page(args[0], date, lines)
    else:
        print(render(lines))
