import 'package:android/features/library/presentation/screens/library_screen.dart';
import 'package:android/features/profile/domain/profile_genre_normalizer.dart';
import 'package:android/features/profile/presentation/screens/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'library_regression_test.dart' show installLocalTestAssets;

LibraryBook book(int id, {String genre = '', List<Object?>? categories}) =>
    LibraryBook(
      id: id,
      title: 'Libro $id',
      author: '',
      year: 0,
      genre: genre,
      isbn: '',
      cover: '',
      synopsis: '',
      googleBooks: categories == null ? null : {'categories': categories},
    );

Widget profile(List<LibraryBook> books, Map<int, BookStatus> statuses) =>
    MaterialApp(
      home: Scaffold(
        body: ProfileScreen(
          onOpenSettings: () {},
          name: 'Lectora',
          username: 'lectora',
          biography: '',
          readingFormat: '',
          annualGoal: 0,
          clubs: const [],
          joinedClubIds: const {},
          onToggleClub: (_) {},
          books: books,
          statuses: statuses,
          progresses: const {},
          reviews: const {},
          favorites: const {},
          favoriteCommunityStories: const [],
          onToggleCommunityStoryFavorite: (_) {},
          onStatusChanged: (_, _) {},
          onProgressChanged: (_, _) {},
          onReviewSaved: (_, _) {},
          onToggleFavorite: (_) {},
          publishedStories: const [],
        ),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(installLocalTestAssets);

  const cases = {
    'Romantic Fiction': ProfileGenre.romance,
    'Fantasy': ProfileGenre.fantasy,
    'Science Fiction': ProfileGenre.scienceFiction,
    'Sci-Fi': ProfileGenre.scienceFiction,
    'Young Adult Fiction': ProfileGenre.youngAdult,
    'Juvenile Fiction': ProfileGenre.children,
    'Mystery & Detective': ProfileGenre.mystery,
    'Thrillers': ProfileGenre.thriller,
    'Horror': ProfileGenre.horror,
    'Action & Adventure': ProfileGenre.adventure,
    'Theater': ProfileGenre.drama,
    'Historical Fiction': ProfileGenre.historical,
    'Poetry': ProfileGenre.poetry,
    'Classic Literature': ProfileGenre.classics,
    'Self-Help / Personal Growth / Self-Esteem': ProfileGenre.selfHelp,
    'Biography & Autobiography': ProfileGenre.biography,
    'Biografía / Autobiografía': ProfileGenre.biography,
    'Non-Fiction': ProfileGenre.nonfiction,
    '  FANTASÍA ': ProfileGenre.fantasy,
    ' CIENCIA   FICCION ': ProfileGenre.scienceFiction,
  };

  for (final entry in cases.entries) {
    test('${entry.key} maps to ${entry.value.label}', () {
      expect(normalizeProfileGenres(book(1, categories: [entry.key])), {
        entry.value,
      });
    });
  }

  test('structured categories take priority and deduplicate aliases', () {
    expect(
      normalizeProfileGenres(
        book(
          1,
          genre: 'Poesía',
          categories: [
            'Fiction / Fantasy',
            'Fantasía',
            'Action & Adventure',
            'Young Adult Fiction / Romance',
          ],
        ),
      ),
      {
        ProfileGenre.fantasy,
        ProfileGenre.adventure,
        ProfileGenre.youngAdult,
        ProfileGenre.romance,
      },
    );
  });

  test('fallback handles composed legacy categories and empty arrays', () {
    for (final categories in [
      null,
      <Object?>[],
      [null, '  '],
    ]) {
      expect(
        normalizeProfileGenres(
          book(
            1,
            genre: 'Biography & Autobiography, Self-Help / Personal Growth',
            categories: categories,
          ),
        ),
        {ProfileGenre.biography, ProfileGenre.selfHelp},
      );
    }
  });

  test('unknown and empty categories never produce an invented genre', () {
    expect(normalizeProfileGenres(book(1)), isEmpty);
    expect(
      normalizeProfileGenres(
        book(
          1,
          genre: 'Poesía',
          categories: [
            ' ',
            'Business & Financial / Leadership',
            'Fiction / General',
          ],
        ),
      ),
      isEmpty,
    );
  });

  testWidgets(
    'profile ranks only finished books with stable ties and top four',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        profile(
          [
            book(1, genre: 'Poesía, Fantasy, Thriller, Action & Adventure'),
            book(2, categories: ['Fantasy', 'Fantasía', 'Young Adult']),
            book(3),
            book(4, genre: 'Romance'),
            book(5, genre: 'Romance'),
          ],
          const {
            1: BookStatus.leido,
            2: BookStatus.leido,
            3: BookStatus.leido,
            4: BookStatus.leyendo,
            5: BookStatus.porLeer,
          },
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Aventura'),
        150,
        scrollable: find.byType(Scrollable).first,
      );

      final ranked = ['Fantasía', 'Juvenil', 'Thriller', 'Aventura'];
      final percentages = ['67%', '33%', '33%', '33%'];
      var previousY = double.negativeInfinity;
      for (var index = 0; index < ranked.length; index++) {
        final label = find.text(ranked[index]);
        final row = find.ancestor(of: label, matching: find.byType(Row)).first;
        expect(
          find.descendant(of: row, matching: find.text(percentages[index])),
          findsOneWidget,
        );
        final currentY = tester.getTopLeft(label).dy;
        expect(currentY, greaterThan(previousY));
        previousY = currentY;
      }
      expect(find.text('Poesía'), findsNothing);
      expect(find.text('Romance'), findsNothing);
      expect(find.text('Fantasy'), findsNothing);
    },
  );

  testWidgets('finished book without a known genre displays the empty state', (
    tester,
  ) async {
    await tester.pumpWidget(
      profile([book(1, genre: 'Unknown')], const {1: BookStatus.leido}),
    );
    final emptyState = find.text(
      'Tus libros leídos no tienen géneros reconocidos.',
    );
    await tester.scrollUntilVisible(
      emptyState,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(emptyState, findsOneWidget);
    expect(find.text('Unknown'), findsNothing);
  });
}
