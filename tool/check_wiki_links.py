"""Checks that every wiki_url of the calendar opens a real article of the Greek Wikipedia.

Run from the project folder: python3 tool/check_wiki_links.py
It asks slowly on purpose (about a minute): Wikipedia refuses fast requests.
"""
import glob, json, time
from urllib.error import HTTPError
from urllib.parse import unquote, urlencode
from urllib.request import Request, urlopen

PREFIX = 'https://el.wikipedia.org/wiki/'


def ask(titles):
    data = urlencode({'action': 'query', 'titles': '|'.join(titles), 'redirects': 1, 'prop': 'pageprops',
                      'ppprop': 'disambiguation', 'format': 'json', 'formatversion': 2}).encode()
    for _ in range(8):
        try:
            return json.load(urlopen(Request('https://el.wikipedia.org/w/api.php', data, {'User-Agent': 'link-check/1.0 (generic script)'}), timeout=30))['query']
        except HTTPError as error:
            if error.code != 429:
                raise
            time.sleep(int(error.headers.get('Retry-After') or 10) + 2)
    raise SystemExit('Wikipedia is busy. Try again later.')


days, empty = {}, 0
for path in sorted(glob.glob('assets/data/*.json')):
    if path.endswith(('extra_quotes.json', 'names.json')):
        continue
    for entry in json.load(open(path, encoding='utf-8')):
        url = entry.get('wiki_url') or ''
        if not url:
            empty += 1
            continue
        assert url.startswith(PREFIX), url
        days.setdefault(unquote(url[len(PREFIX):]).replace('_', ' '), []).append(entry['saint'])

titles, bad = sorted(days), 0
for i in range(0, len(titles), 40):
    part = titles[i:i + 40]
    reply = ask(part)
    moved = {x['from']: x['to'] for x in reply.get('normalized', []) + reply.get('redirects', [])}
    pages = {p['title']: p for p in reply['pages']}
    for title in part:
        final = title
        while final in moved:
            final = moved[final]
        page = pages.get(final, {'missing': True})
        if page.get('missing') or page.get('invalid') or page.get('pageprops'):
            bad += 1
            print('WRONG', title, '|', ', '.join(days[title]))
    time.sleep(3)
print(sum(map(len, days.values())), 'links to', len(titles), 'articles,', bad, 'wrong;', empty, 'entries without a link')
