"""Check the static site without sending search terms or requests off device."""
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import unquote, urljoin, urlsplit


ROOT = Path(__file__).resolve().parents[1]


class Page(HTMLParser):
    def __init__(self, path):
        super().__init__()
        self.ids = set()
        self.links = []
        self.path = '/' + path.relative_to(ROOT).as_posix()
        self.feed(path.read_text(encoding='utf-8'))
        self.close()

    def handle_starttag(self, tag, attrs):
        for key, value in attrs:
            if key == 'id':
                self.ids.add(value)
            if key in ('src', 'href') and value:
                target = urlsplit(urljoin(self.path, value))
                if not target.scheme and not target.netloc:
                    self.links.append((self.getpos()[0], target))


def main():
    # Compare exact names even on case-insensitive Windows runners.
    files = {'/' + p.relative_to(ROOT).as_posix(): p for p in ROOT.rglob('*')
             if not p.relative_to(ROOT).parts[0].startswith(('.', '_')) and p.is_file()}
    pages = {key: Page(path) for key, path in files.items() if key.endswith('.html')}
    if '/index.html' not in pages:
        raise SystemExit('Site homepage missing')
    errors = []
    for page in pages.values():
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
