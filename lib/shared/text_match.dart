/// 忽略大小写查找 [token] 的位置，找不到返回 -1。
/// 中文等没有大小写的词直接查原文，长文章不必整篇转成小写。
int indexOfIgnoreCase(String text, String token) {
  final lower = token.toLowerCase();
  return lower == token.toUpperCase()
      ? text.indexOf(token)
      : text.toLowerCase().indexOf(lower);
}

bool containsIgnoreCase(String text, String token) =>
    indexOfIgnoreCase(text, token) >= 0;

/// 截取一段；不会把表情符号切成半个（半个字符会让文字控件报错）。
String safeSubstring(String text, int start, int end) {
  bool splits(int i) =>
      i > 0 && i < text.length && (text.codeUnitAt(i) & 0xFC00) == 0xDC00;
  return text.substring(
    splits(start) ? start - 1 : start,
    splits(end) ? end + 1 : end,
  );
}
