/// The summary as a page for the system's print dialog. Every word, name and note goes
/// through [HtmlEscape]: it must stay text, whatever she typed. No scripts, nothing fetched.
library;

import 'dart:convert';

import '../../domain/models.dart';
import 'summary_document.dart';

const _escape = HtmlEscape();

/// The print styles of the web app, with the phone's own fonts for Malayalam.
const _style =
    'body{margin:0;color:#000;background:#fff;font:10.5pt/1.35 system-ui,"Noto Sans Malayalam","Malayalam Sangam MN",sans-serif;overflow-wrap:break-word}'
    'h1,h2,p,ul,table{margin:12px 0 0}'
    'h1{font-size:24px;line-height:1.33}h2{font-size:19px;line-height:1.44}'
    ':lang(ml) h1{font-size:21px}'
    'ul{padding-left:1.25rem}'
    'table{width:100%;table-layout:fixed;border-collapse:collapse;text-align:left;font-size:14px;font-variant-numeric:tabular-nums}'
    'th,td{padding:8px 8px 8px 0;border-bottom:1px solid #999;vertical-align:top;font-weight:450;text-align:left}'
    'thead th{font-weight:600}'
    'h2{break-after:avoid}tr,li{break-inside:avoid}'
    '.small{font-size:14px}';

String summaryHtml(List<DocBlock> blocks, Lang lang) {
  final body = StringBuffer();
  String e(String text) => _escape.convert(text);
  for (final block in blocks) {
    switch (block) {
      case DocTitle(:final text):
        body.write('<h1>${e(text)}</h1>');
      case DocHeading(:final text):
        body.write('<h2>${e(text)}</h2>');
      case DocText(:final text, :final small):
        body.write('<p${small ? ' class="small"' : ''}>${e(text)}</p>');
      case DocList(:final items):
        body.write('<ul>${[for (final item in items) '<li>${e(item)}</li>'].join()}</ul>');
      case DocTable(:final head, :final rows):
        body
          ..write('<table><thead><tr>${[for (final h in head) '<th scope="col">${e(h)}</th>'].join()}</tr></thead><tbody>')
          ..write(
            [
              for (final row in rows) '<tr><th scope="row">${e(row.first)}</th>${[for (final cell in row.skip(1)) '<td>${e(cell)}</td>'].join()}</tr>',
            ].join(),
          )
          ..write('</tbody></table>');
      case DocMore():
        break;
    }
  }
  return '<!doctype html><html lang="${lang.name}"><head><meta charset="utf-8">'
      '<meta name="viewport" content="width=device-width,initial-scale=1">'
      '<meta http-equiv="Content-Security-Policy" content="default-src \'none\'; style-src \'unsafe-inline\'">'
      '<title>LunaCare</title><style>$_style</style></head><body>$body</body></html>';
}
