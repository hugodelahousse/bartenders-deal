# trim.py in.html out.html url date: drop what the importer ignores (non-JSON-LD scripts, styles,
# svg, comments, iframes, most attributes), collapse whitespace, and stamp source + fetch date.
import re, sys
src, out, url, date = sys.argv[1:5]
s = open(src, encoding='utf-8', errors='replace').read()
def keep_script(m):
    tag = m.group(0)
    return tag if re.search(r'application/ld\+json', m.group(1), re.I) else ''
s = re.sub(r'<script\b([^>]*)>.*?</script\s*>', keep_script, s, flags=re.S|re.I)
s = re.sub(r'<(style|svg|noscript|iframe|template|picture|video|button|select)\b.*?</\1\s*>', '', s, flags=re.S|re.I)
s = re.sub(r'<!--.*?-->', '', s, flags=re.S)
s = re.sub(r'<(img|source|input|use|path)\b[^>]*>', '', s, flags=re.I)
s = re.sub(r'<link\b(?![^>]*rel="?(amphtml|canonical))[^>]*>', '', s, flags=re.I)
s = re.sub(r'<meta\b(?![^>]*(property|name|itemprop)=)[^>]*>', '', s, flags=re.I)
KEEP = {'class','id','itemprop','itemtype','itemscope','property','typeof','content','rel','type','name','href','datetime'}
def attrs(m):
    tag, rest = m.group(1), m.group(2)
    kept = []
    for a in re.finditer(r'([a-zA-Z:-]+)(?:\s*=\s*("[^"]*"|\'[^\']*\'|[^\s>]+))?', rest):
        n = a.group(1).lower()
        if n in KEEP and not (n == 'href' and tag.lower() not in ('a', 'link')):
            v = a.group(2) or ''
            if n == 'class': v = '"' + ' '.join(w for w in v.strip('"\'').split() if len(w) < 60) + '"'
            kept.append(n + ('=' + v if v else ''))
    return '<' + tag + (' ' + ' '.join(kept) if kept else '') + '>'
s = re.sub(r'<([a-zA-Z][a-zA-Z0-9]*)\b((?:[^>"\']|"[^"]*"|\'[^\']*\')*)>', attrs, s)
s = re.sub(r'[ \t\r\f\v]+', ' ', s)
s = re.sub(r'\n\s*\n+', '\n', s)
s = re.sub(r'<(div|span)>\s*</\1>', '', s)
s = re.sub(r'<(div|span)>\s*</\1>', '', s)
header = '<!-- source: %s\n     fetched: %s, trimmed by tools/url-import/trim.py -->\n' % (url, date)
open(out, 'w').write(header + s.strip() + '\n')
print(out.split('/')[-1], len(s))
