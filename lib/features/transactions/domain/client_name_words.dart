import 'client_name_search_key.dart';

const maxClientNameWords = 200;
const maxSearchWordLength = 15;

final _wordSeparators = RegExp('[\\s\\-.,\'/()_\u060C\u2019]+');
const _arabicDefiniteArticle = '\u0627\u0644';
const _latinArticles = ['el', 'al'];

List<String> searchWordsOf(String text) {
  return [
    for (final word in clientNameSearchKey(text).split(_wordSeparators))
      if (word.isNotEmpty)
        word.length > maxSearchWordLength
            ? word.substring(0, maxSearchWordLength)
            : word,
  ];
}

List<String> clientNameWords(String clientName) {
  final words = <String>{};
  for (final word in searchWordsOf(clientName)) {
    words.addAll(_prefixesOf(word));
    final withoutArticle = _withoutLeadingArticle(word);
    if (withoutArticle != null) words.addAll(_prefixesOf(withoutArticle));
  }
  return words.take(maxClientNameWords).toList();
}

bool clientNameMatches(String clientName, List<String> queryWords) {
  final nameWords = clientNameWords(clientName).toSet();
  return queryWords.every(nameWords.contains);
}

String? longestSearchWord(List<String> queryWords) {
  String? longest;
  for (final word in queryWords) {
    if (longest == null || word.length > longest.length) longest = word;
  }
  return longest;
}

Iterable<String> _prefixesOf(String word) sync* {
  for (var length = 1; length <= word.length; length++) {
    yield word.substring(0, length);
  }
}

String? _withoutLeadingArticle(String word) {
  if (word.startsWith(_arabicDefiniteArticle) && word.length >= 4) {
    return word.substring(_arabicDefiniteArticle.length);
  }
  for (final article in _latinArticles) {
    if (word.startsWith(article) && word.length >= article.length + 3) {
      return word.substring(article.length);
    }
  }
  return null;
}
