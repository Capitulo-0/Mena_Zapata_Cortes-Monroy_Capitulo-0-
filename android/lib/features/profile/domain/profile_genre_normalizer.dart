import '../../library/models/library_book.dart';

enum ProfileGenre {
  romance('Romance'),
  youngAdult('Juvenil'),
  fantasy('Fantasía'),
  scienceFiction('Ciencia ficción'),
  mystery('Misterio'),
  thriller('Thriller'),
  horror('Terror'),
  adventure('Aventura'),
  drama('Drama'),
  historical('Histórico'),
  poetry('Poesía'),
  classics('Clásicos'),
  selfHelp('Autoayuda'),
  biography('Biografía / Autobiografía'),
  nonfiction('No ficción'),
  children('Infantil');

  const ProfileGenre(this.label);

  final String label;
}

const _aliases = <String, ProfileGenre>{
  'romantic fiction': ProfileGenre.romance,
  'romance clasico': ProfileGenre.romance,
  'young adult': ProfileGenre.youngAdult,
  'young adult fiction': ProfileGenre.youngAdult,
  'fantasy': ProfileGenre.fantasy,
  'science fiction': ProfileGenre.scienceFiction,
  'sci-fi': ProfileGenre.scienceFiction,
  'mystery': ProfileGenre.mystery,
  'mystery & detective': ProfileGenre.mystery,
  'misterio gotico': ProfileGenre.mystery,
  'thrillers': ProfileGenre.thriller,
  'horror': ProfileGenre.horror,
  'terror gotico': ProfileGenre.horror,
  'action & adventure': ProfileGenre.adventure,
  'adventure': ProfileGenre.adventure,
  'theater': ProfileGenre.drama,
  'theatre': ProfileGenre.drama,
  'teatro': ProfileGenre.drama,
  'historical fiction': ProfileGenre.historical,
  'ficcion historica': ProfileGenre.historical,
  'poetry': ProfileGenre.poetry,
  'classics': ProfileGenre.classics,
  'classic literature': ProfileGenre.classics,
  'clasico': ProfileGenre.classics,
  'self-help': ProfileGenre.selfHelp,
  'self help': ProfileGenre.selfHelp,
  'personal growth': ProfileGenre.selfHelp,
  'self-esteem': ProfileGenre.selfHelp,
  'biography & autobiography': ProfileGenre.biography,
  'biography': ProfileGenre.biography,
  'autobiography': ProfileGenre.biography,
  'biografia': ProfileGenre.biography,
  'autobiografia': ProfileGenre.biography,
  'nonfiction': ProfileGenre.nonfiction,
  'non-fiction': ProfileGenre.nonfiction,
  'juvenile fiction': ProfileGenre.children,
};

final _spaces = RegExp(r'\s+');
final _slash = RegExp(r'\s*/\s*');
final _combiningMarks = RegExp(r'[\u0300-\u036f]');

String _categoryKey(String value) => value
    .trim()
    .toLowerCase()
    .replaceAll(_combiningMarks, '')
    .replaceAll(RegExp('[áàäâ]'), 'a')
    .replaceAll(RegExp('[éèëê]'), 'e')
    .replaceAll(RegExp('[íìïî]'), 'i')
    .replaceAll(RegExp('[óòöô]'), 'o')
    .replaceAll(RegExp('[úùüû]'), 'u')
    .replaceAll(_spaces, ' ')
    .replaceAll(_slash, '/');

final _genresByKey = <String, ProfileGenre>{
  ..._aliases,
  for (final genre in ProfileGenre.values) _categoryKey(genre.label): genre,
};

Set<ProfileGenre> normalizeProfileGenres(LibraryBook book) {
  final rawCategories = book.googleBooks?['categories'];
  final categories = rawCategories is List
      ? rawCategories
            .whereType<String>()
            .where((category) => category.trim().isNotEmpty)
            .toList()
      : const <String>[];

  final genres = <ProfileGenre>{};
  for (final category in categories.isEmpty ? [book.genre] : categories) {
    final key = _categoryKey(category);
    final fullMatch = _genresByKey[key];
    if (fullMatch != null) {
      genres.add(fullMatch);
      continue;
    }
    // Match complete phrases before interpreting commas and hierarchy levels.
    for (final group in key.split(',')) {
      final phrase = group.trim();
      final groupMatch = _genresByKey[phrase];
      if (groupMatch != null) {
        genres.add(groupMatch);
        continue;
      }
      for (final part in phrase.split('/')) {
        final genre = _genresByKey[part.trim()];
        if (genre != null) genres.add(genre);
      }
    }
  }
  return genres;
}
