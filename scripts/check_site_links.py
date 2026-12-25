"""Check the static site without sending search terms or requests off device."""
from html.parser import HTMLParser
import json
from pathlib import Path
from urllib.parse import unquote, urljoin, urlsplit


ROOT = Path(__file__).resolve().parents[1]
SITE = 'https://basistrace.app'


class Page(HTMLParser):
    def __init__(self, path):
        super().__init__()
        self.ids = set()
        self.links = []
        self.meta = {}
        self.title = ''
        self.schema = []
        self.capture = None
        self.path = '/' + path.relative_to(ROOT).as_posix()
        self.feed(path.read_text(encoding='utf-8'))
        self.close()

    def handle_starttag(self, tag, attrs):
        attributes = dict(attrs)
        if tag == 'title':
            self.capture = 'title'
        elif tag == 'script' and attributes.get('type') == 'application/ld+json':
            self.capture = 'schema'
        elif tag == 'link' and attributes.get('rel') == 'canonical':
            self.meta['canonical'] = attributes.get('href')
        elif tag == 'meta' and 'property' in attributes:
            self.meta[attributes['property']] = attributes.get('content')
        for key, value in attrs:
            if key == 'id':
                self.ids.add(value)
            if key in ('src', 'href') and value:
                target = urlsplit(urljoin(self.path, value))
                if not target.scheme and not target.netloc:
                    self.links.append((self.getpos()[0], target))

    def handle_data(self, data):
        if self.capture == 'title':
            self.title += data
        elif self.capture == 'schema':
            self.schema.append(json.loads(data))

    def handle_endtag(self, tag):
        if tag in ('title', 'script'):
            self.capture = None


def main():
    # Compare exact names even on case-insensitive Windows runners.
    files = {'/' + p.relative_to(ROOT).as_posix(): p for p in ROOT.rglob('*')
             if not p.relative_to(ROOT).parts[0].startswith(('.', '_')) and p.is_file()}
    pages = {key: Page(path) for key, path in files.items() if key.endswith('.html')}
    if '/index.html' not in pages:
        raise SystemExit('Site homepage missing')
    errors = []
    for page in pages.values():
        canonical = SITE + page.path.removesuffix('index.html')
        expected = {'canonical': canonical, 'og:url': canonical,
                    'og:title': page.title, 'og:site_name': 'BasisTrace.app'}
        for key, value in expected.items():
            if page.meta.get(key) != value:
                errors.append(f'{page.path}: expected {key} = {value}')
        image = urlsplit(page.meta.get('og:image', ''))
        if (not page.meta.get('og:description') or 'BasisTrace.app' not in page.title
                or image.path not in files or SITE != f'{image.scheme}://{image.netloc}'):
            errors.append(f'{page.path}: check title, social description and image')
        if page.path == '/index.html' and not any(
                item.get('@type') == 'SoftwareApplication' and item.get('url') == canonical
                and item.get('publisher', {}).get('@type') == 'Organization'
                and item['publisher'].get('url') == canonical for item in page.schema):
            errors.append('Missing application or publisher identity on homepage')
        for line, url in page.links:
            path = unquote(url.path)
            if path.endswith('/'):
                path += 'index.html'
            if path not in files or (url.fragment and path in pages
                                     and unquote(url.fragment) not in pages[path].ids):
                errors.append(f'{page.path}:{line}: missing {url.geturl()}')
    if errors:
        raise SystemExit('\n'.join(errors))
    print(f'Checked {sum(len(p.links) for p in pages.values())} local links across {len(pages)} pages.')


if __name__ == '__main__':
    main()
