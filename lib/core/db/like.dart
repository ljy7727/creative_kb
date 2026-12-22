/// 转义 LIKE 通配符，使用户输入按字面匹配；须配合 `ESCAPE '\\'` 使用。
String escapeLike(String value) =>
    value.replaceAll(r'\', r'\\').replaceAll('%', r'\%').replaceAll('_', r'\_');
