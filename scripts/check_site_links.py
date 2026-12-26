"""Check the static site without sending search terms or requests off device."""
from html.parser import HTMLParser
import json
from pathlib import Path
from urllib.parse import unquote, urljoin, urlsplit
from xml.etree import ElementTree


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
        elif tag == 'meta' and ('property' in attributes or 'name' in attributes):
            key = attributes.get('property') or attributes.get('name')
            self.meta[key] = attributes.get('content')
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
                    'og:title': page.title, 'og:site_name': 'BasisTrace.app',
                    'twitter:title': page.title, 'twitter:image': page.meta.get('og:image')}
        for key, value in expected.items():
            if page.meta.get(key) != value:
                errors.append(f'{page.path}: expected {key} = {value}')
        for req_meta in ('og:description', 'og:image:alt', 'twitter:card', 'twitter:description', 'description'):
            if not page.meta.get(req_meta):
                errors.append(f'{page.path}: missing {req_meta}')
        image = urlsplit(page.meta.get('og:image', ''))
        if ('BasisTrace.app' not in page.title
                or image.path not in files or SITE != f'{image.scheme}://{image.netloc}'):
            errors.append(f'{page.path}: check title, social description and image')
        if not page.schema:
            errors.append(f'{page.path}: missing JSON-LD structured data')
        def _check_schema_urls(node):
            if isinstance(node, dict):
                for key, value in node.items():
                    if key in ('url', 'sameAs', '@id', 'item') and value:
                        text = json.dumps(value).lower()
                        if 'basistrace.com' in text:
                            errors.append(f'{page.path}: JSON-LD {key} must not reference basistrace.com')
                        if 'cryptogainz.store' in text:
                            errors.append(f'{page.path}: JSON-LD {key} must not reference cryptogainz.store')
                    else:
                        _check_schema_urls(value)
            elif isinstance(node, list):
                for item in node:
                    _check_schema_urls(item)

        for block in page.schema:
            if 'basistrace.com' in json.dumps(block).lower():
                errors.append(f'{page.path}: JSON-LD must not reference basistrace.com')
            _check_schema_urls(block)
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
    sitemap_path = ROOT / 'sitemap.xml'
    if not sitemap_path.is_file():
        errors.append('Missing sitemap.xml')
    else:
        tree = ElementTree.fromstring(sitemap_path.read_text(encoding='utf-8'))
        sitemap_urls = {el.text.strip() for el in tree.findall('{*}url/{*}loc') if el.text}
        expected_urls = {SITE + p.path.removesuffix('index.html') for p in pages.values()}
        if sitemap_urls != expected_urls:
            errors.append(f'sitemap.xml mismatch: missing={sorted(expected_urls - sitemap_urls)} extra={sorted(sitemap_urls - expected_urls)}')
    llms_path = ROOT / 'llms.txt'
    if not llms_path.is_file() or f'{SITE}/' not in llms_path.read_text(encoding='utf-8'):
        errors.append('Missing or invalid llms.txt')
    if errors:
        raise SystemExit('\n'.join(errors))
    print(f'Checked {sum(len(p.links) for p in pages.values())} local links across {len(pages)} pages (SEO, JSON-LD, sitemap, llms.txt OK).')


if __name__ == '__main__':
    main()
