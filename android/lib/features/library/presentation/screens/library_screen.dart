import 'dart:async';

import '../../../writer/models/writer_publication.dart';
import '../../../writer/services/writer_repository.dart';
import '../../../writer/presentation/screens/published_story_screen.dart';

import '../../../epub/data/epub_store.dart';
import '../../../epub/data/epub_file_access.dart';
import '../../../epub/data/epub_repository.dart';
import '../../../epub/models/imported_epub.dart';
import '../../../epub/presentation/imported_epub_section.dart';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/network/api_client.dart';
import '../../models/book_review.dart';
import '../../../social/data/social_api_repository.dart';
import '../../../social/data/social_book_resolver.dart';
import '../../../social/models/social_review.dart';
import '../../models/book_status.dart';
import '../../models/library_book.dart';
import '../../models/personal_library_list.dart';
import '../controllers/library_controller.dart';
import '../dialogs/library_review_dialog.dart';
import '../dialogs/library_export_dialogs.dart';
import '../dialogs/personal_list_dialogs.dart';
import '../widgets/personal_lists_view.dart';
import 'library_book_detail_screen.dart';
import '../widgets/library_book_card.dart';
import '../widgets/library_saved_community_story_card.dart';
import '../widgets/library_feedback_widgets.dart';
import '../widgets/library_header.dart';
import '../widgets/library_search_field.dart';
import '../widgets/library_status_counters.dart';
import '../widgets/library_view_selector.dart';

export '../../models/book_review.dart';
export '../../models/book_status.dart';
export '../../models/library_book.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({
    super.key,
    this.socialApi,
    this.onReadBook,
    this.syncController,
    this.onAddBook,
    this.epubStore,
    this.epubFiles = const SystemEpubFileAccess(),
    this.epubReaderBuilder,
    this.dataAvailable = true,
    this.onRemoveBook,
    required this.books,
    required this.statuses,
    required this.progresses,
    required this.reviews,
    required this.favorites,
    required this.currentName,
    required this.currentUsername,
    required this.onOpenProfile,
    required this.onStatusChanged,
    required this.onProgressChanged,
    required this.onReviewSaved,
    required this.onToggleFavorite,
    this.isGuest = false,
    this.onGuestRestrictedAction,
    this.savedCommunityStories = const [],
    this.communityWriterRepository,
    this.onRemoveCommunityStory,
    this.onRefreshCommunityStories,
    this.onOpenCommunityAuthor,
  });

  final ApiClient? socialApi;
  final LibraryController? syncController;
  final VoidCallback? onAddBook;
  final EpubStore? epubStore;
  final EpubFileAccess epubFiles;
  final Widget Function(ValidatedEpub, EpubRepository, String)?
  epubReaderBuilder;
  final List<LibraryBook> books;
  final Map<int, BookStatus> statuses;
  final Map<int, int> progresses;
  final Map<int, BookReview> reviews;
  final Set<int> favorites;
  final String currentName;
  final String currentUsername;
  final VoidCallback onOpenProfile;

  final FutureOr<void> Function(int bookId, BookStatus status) onStatusChanged;
  final FutureOr<void> Function(int bookId, int progress) onProgressChanged;
  final void Function(int bookId, BookReview review) onReviewSaved;
  final void Function(int bookId) onToggleFavorite;
  final Future<int?> Function(BuildContext context, int bookId)? onReadBook;
  final Future<bool> Function(BuildContext context, int bookId)? onRemoveBook;
  final bool isGuest;
  final bool dataAvailable;
  final List<WriterPublication> savedCommunityStories;
  final CommunityWriterRepository? communityWriterRepository;
  final Future<void> Function(String id)? onRemoveCommunityStory;
  final Future<bool> Function()? onRefreshCommunityStories;
  final ValueChanged<WriterPublication>? onOpenCommunityAuthor;
  final VoidCallback? onGuestRestrictedAction;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  bool _blockGuestAction() {
    if (!widget.isGuest) {
      return false;
    }
    widget.onGuestRestrictedAction?.call();
    return true;
  }

  final Map<int, Future<SocialReview?>> _cardReviews = {};
  String? _reviewUid;
  ApiClient? _reviewApi;
  bool _openingReview = false;

  Future<SocialReview?> _loadOwnReview(
    LibraryBook book,
    ApiClient api,
    String uid,
  ) async {
    final target = await SocialBookResolver(
      api,
      expectedUid: uid,
    ).fromLibrary(book);
    return SocialApiRepository(api, expectedUid: uid).ownReview(target);
  }

  void _invalidateCardReview(int bookId) {
    if (mounted) setState(() => _cardReviews.remove(bookId));
  }

  @override
  void didUpdateWidget(covariant LibraryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.socialApi != widget.socialApi ||
        oldWidget.isGuest != widget.isGuest ||
        oldWidget.books != widget.books ||
        oldWidget.statuses != widget.statuses) {
      _cardReviews.clear();
    }
  }

  final TextEditingController _searchController = TextEditingController();

  List<ImportedEpub> _epubBooks = const [];
  String _view = 'libros';
  String _filter = 'leyendo';
  String _query = '';
  bool _showFinishSuccess = false;
  String? _openingSavedStory;

  Future<void> _openSavedStory(WriterPublication publication) async {
    if (_openingSavedStory != null ||
        widget.communityWriterRepository == null) {
      return;
    }
    setState(() => _openingSavedStory = publication.id);
    try {
      final story = await widget.communityWriterRepository!.readPublication(
        publication.id,
      );
      if (!mounted) {
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PublishedStoryScreen(
            socialApi: widget.socialApi,
            isGuest: widget.isGuest,
            onGuestRestrictedAction: widget.onGuestRestrictedAction,
            story: story,
            currentUsername: widget.currentUsername,
            authorUsername: publication.author,
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No pudimos abrir esta historia.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _openingSavedStory = null);
      }
    }
  }

  final List<PersonalLibraryList> _personalLists = <PersonalLibraryList>[];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<LibraryBook> get _booksInLibrary {
    if (!widget.dataAvailable) return [];
    return widget.books
        .where((book) => widget.statuses.containsKey(book.id))
        .toList();
  }

  List<LibraryBook> get _filteredBooks {
    var result = _booksInLibrary;

    result = result.where((book) {
      final status = widget.statuses[book.id];
      if (_filter == 'leyendo') return status == BookStatus.leyendo;
      if (_filter == 'porLeer') return status == BookStatus.porLeer;
      if (_filter == 'leidos') return status == BookStatus.leido;
      return false;
    }).toList();

    final q = _query.trim().toLowerCase();
    if (q.isNotEmpty) {
      result = result.where((book) {
        return book.title.toLowerCase().contains(q) ||
            book.author.toLowerCase().contains(q) ||
            book.genre.toLowerCase().contains(q);
      }).toList();
    }

    return result;
  }

  // Las historias guardadas son publicaciones de Writer, no libros del catálogo.
  // Se muestran solamente en «Por leer» y respetan la búsqueda de Library.
  List<WriterPublication> get _filteredSavedStories {
    if (_filter != 'porLeer' || widget.isGuest) {
      return const <WriterPublication>[];
    }
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) {
      return widget.savedCommunityStories;
    }
    return widget.savedCommunityStories.where((story) {
      return story.title.toLowerCase().contains(query) ||
          story.author.toLowerCase().contains(query) ||
          story.genre.toLowerCase().contains(query);
    }).toList();
  }

  int _count(BookStatus status) {
    return _booksInLibrary
            .where((b) => widget.statuses[b.id] == status)
            .length +
        _epubBooks.where((b) => _epubStatus(b) == status).length +
        (status == BookStatus.porLeer && !widget.isGuest
            ? widget.savedCommunityStories.length
            : 0);
  }

  BookStatus _epubStatus(ImportedEpub book) => book.cfi.isEmpty
      ? BookStatus.porLeer
      : book.progress >= .99
      ? BookStatus.leido
      : BookStatus.leyendo;

  List<ImportedEpub> get _filteredEpubs => _epubBooks.where((book) {
    final status = _epubStatus(book);
    if (_filter == 'leyendo' && status != BookStatus.leyendo ||
        _filter == 'porLeer' && status != BookStatus.porLeer ||
        _filter == 'leidos' && status != BookStatus.leido) {
      return false;
    }
    final q = _query.trim().toLowerCase();
    return q.isEmpty ||
        [
          book.title,
          book.author,
          book.fileName,
          'EPUB local',
        ].any((text) => text.toLowerCase().contains(q));
  }).toList();

  @override
  Widget build(BuildContext context) => ImportedEpubSection(
    store: widget.epubStore,
    files: widget.epubFiles,
    readerBuilder: widget.epubReaderBuilder,
    libraryBuilderWithImport: (books, buildEpubCard, importFeedback, onImport) {
      _epubBooks = books;
      return _buildLibrary(importFeedback, buildEpubCard, onImport);
    },
  );

  Widget _buildLibrary(
    Widget importFeedback,
    Widget Function(ImportedEpub) buildEpubCard,
    VoidCallback? onImport,
  ) {
    return ColoredBox(
      color: AppColors.backgroundOf(context),
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            final controller = widget.syncController;
            final refreshStories = widget.isGuest
                ? null
                : widget.onRefreshCommunityStories;

            final results = await Future.wait<bool>([
              if (controller != null) controller.load() else Future.value(true),
              if (refreshStories != null) refreshStories() else Future.value(true),
            ]);
            final booksOk = results[0];
            final storiesOk = results[1];

            if (!mounted || (booksOk && storiesOk)) {
              return;
            }

            final message = [
              if (!booksOk)
                controller?.error ?? 'No pudimos actualizar tu biblioteca.',
              if (!storiesOk) 'No pudimos actualizar tus historias guardadas.',
            ].join(' ');
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(content: Text(message)));
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            // Reserve space for floating navigation, transient feedback and the
            // system inset so the last card's actions remain reachable.
            padding: EdgeInsets.fromLTRB(
              16,
              14,
              16,
              208 + MediaQuery.viewPaddingOf(context).bottom,
            ),
            children: [
              _buildHeader(onImport),
              if (widget.syncController?.busy == true)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 4),
                  child: LinearProgressIndicator(minHeight: 2),
                ),
              if (widget.syncController?.error != null) ...[
                const SizedBox(height: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 96),
                  child: SingleChildScrollView(
                    child: Text(
                      widget.syncController!.error!,
                      key: const ValueKey('library-sync-error'),
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondaryOf(context),
                      ),
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: widget.syncController!.busy
                        ? null
                        : widget.syncController!.retry,
                    child: const Text('Reintentar'),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              _buildViewSelector(),
              const SizedBox(height: 12),
              if (_view == 'libros') ...[
                importFeedback,
                _buildSearch(),
                const SizedBox(height: 10),
                _buildCounters(),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  child: _showFinishSuccess
                      ? Padding(
                          key: const ValueKey('finish-success'),
                          padding: const EdgeInsets.only(top: 10),
                          child: _buildFinishSuccessMessage(),
                        )
                      : const SizedBox.shrink(
                          key: ValueKey('finish-success-empty'),
                        ),
                ),
                const SizedBox(height: 12),
                if (!widget.dataAvailable)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Los libros sincronizados no están disponibles. Puedes leer tus EPUB locales.',
                    ),
                  ),
                if (widget.dataAvailable &&
                    _filteredBooks.isEmpty &&
                    _filteredEpubs.isEmpty &&
                    _filteredSavedStories.isEmpty)
                  _buildEmptyState()
                else ...[
                  ..._filteredBooks.map(_buildBookCard),
                  ..._filteredSavedStories.map(
                    (story) => LibrarySavedCommunityStoryCard(
                      key: ValueKey('library-saved-story-${story.id}'),
                      story: story,
                      loading: _openingSavedStory == story.id,
                      onRead: () => _openSavedStory(story),
                      onAuthorTap: widget.onOpenCommunityAuthor == null
                          ? null
                          : () => widget.onOpenCommunityAuthor!(story),
                    ),
                  ),
                  ..._filteredEpubs.map(buildEpubCard),
                ],
              ] else
                _buildListsView(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(VoidCallback? onImport) {
    return LibraryHeader(
      currentName: widget.currentName,
      onOptionsTap: () => _showLibraryOptions(onImport),
    );
  }

  Widget _buildViewSelector() {
    return LibraryViewSelector(
      view: _view,
      onChanged: (view) {
        if (_view == view) return;

        setState(() {
          _view = view;
        });
      },
    );
  }

  Widget _buildSearch() {
    return LibrarySearchField(
      controller: _searchController,
      query: _query,
      onChanged: (value) {
        setState(() {
          _query = value;
        });
      },
      onClear: () {
        _searchController.clear();
        setState(() {
          _query = '';
        });
      },
    );
  }

  Widget _buildCounters() {
    return LibraryStatusCounters(
      filter: _filter,
      readingCount: _count(BookStatus.leyendo),
      pendingCount: _count(BookStatus.porLeer),
      readCount: _count(BookStatus.leido),
      onChanged: (filter) {
        if (_filter == filter) return;

        setState(() {
          _filter = filter;
        });
      },
    );
  }

  Widget _buildEmptyState() {
    return LibraryEmptyState(
      libraryEmpty:
          _booksInLibrary.isEmpty &&
          _epubBooks.isEmpty &&
          widget.savedCommunityStories.isEmpty,
    );
  }

  Widget _buildBookCard(LibraryBook book) {
    final status = widget.statuses[book.id] ?? BookStatus.porLeer;
    final progress = widget.progresses[book.id] ?? 0;
    final api = widget.socialApi;
    final uid = widget.isGuest ? null : api?.auth.currentUser?.uid;
    if (_reviewUid != uid || _reviewApi != api) {
      _cardReviews.clear();
      _reviewUid = uid;
      _reviewApi = api;
    }
    return FutureBuilder<SocialReview?>(
      key: ValueKey('review-$uid-${book.id}'),
      future: api == null || uid == null || status != BookStatus.leido
          ? null
          : _cardReviews.putIfAbsent(
              book.id,
              () => _loadOwnReview(book, api, uid),
            ),
      builder: (context, snapshot) {
        final own =
            uid != null &&
                api?.auth.currentUser?.uid == uid &&
                snapshot.connectionState == ConnectionState.done &&
                !snapshot.hasError
            ? snapshot.data
            : null;
        final review = own == null
            ? null
            : BookReview(
                rating: own.rating,
                text: own.reviewText ?? '',
                isPublic: own.visibility == ReviewVisibility.public,
              );
        return LibraryBookCard(
          book: book,
          status: status,
          progress: progress,
          review: review,
          reviewOnlyMe: own?.visibility == ReviewVisibility.private,
          onOpen: () => _openBookDetail(book),
          onRemove: widget.onRemoveBook == null
              ? null
              : () => _removeBook(book),
          onStartReading: () async {
            await widget.onReadBook?.call(context, book.id);
            if (mounted) setState(() {});
          },
          onAdvance: () async {
            await widget.onReadBook?.call(context, book.id);

            if (mounted) setState(() {});
          },
          onFinish: () async {
            await widget.onStatusChanged(book.id, BookStatus.leido);
            if (!mounted || widget.statuses[book.id] != BookStatus.leido) {
              return;
            }

            setState(() {
              _showFinishSuccess = true;
            });

            Future<void>.delayed(const Duration(milliseconds: 2500), () {
              if (!mounted) return;

              setState(() {
                _showFinishSuccess = false;
              });
            });
          },
          onReviewTap: () => _openReviewEditor(book),
        );
      },
    );
  }

  Widget _buildFinishSuccessMessage() {
    return const LibraryFinishSuccessMessage();
  }

  Widget _buildListsView() {
    return PersonalListsView(
      lists: _personalLists,
      onCreateList: _showCreateListSheet,
      onOpenList: _showPersonalListDetail,
      onOpenMenu: _showPersonalListMiniMenu,
    );
  }

  Future<void> _showPersonalListMiniMenu(int index) async {
    final list = _personalLists[index];

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (sheetContext) {
        return Container(
          padding: const EdgeInsets.fromLTRB(18, 9, 18, 18),
          decoration: BoxDecoration(
            color: AppColors.backgroundOf(context),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            border: Border(
              top: BorderSide(color: AppColors.gold.withValues(alpha: 0.32)),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.deepOf(context),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Text(list.emoji, style: const TextStyle(fontSize: 20)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        list.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.merriweather(
                          color: AppColors.textPrimaryOf(context),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _libraryOptionTile(
                  icon: Icons.playlist_add_rounded,
                  title: 'Agregar libro',
                  highlighted: true,
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    Future<void>.delayed(
                      const Duration(milliseconds: 160),
                      () => _showAddBookToListSheet(index),
                    );
                  },
                ),
                const SizedBox(height: 8),
                _libraryOptionTile(
                  icon: Icons.edit_outlined,
                  title: 'Editar lista',
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    Future<void>.delayed(
                      const Duration(milliseconds: 160),
                      () => _showEditListSheet(index),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showAddBookToListSheet(int index) async {
    final list = _personalLists[index];

    final selected = await PersonalListDialogs.showAddBooksSheet(
      context: context,
      list: list,
      booksInLibrary: _booksInLibrary,
      statuses: widget.statuses,
    );

    if (selected == null || !mounted) {
      return;
    }

    setState(() {
      _personalLists[index] = list.copyWith(bookIds: selected.toList());
    });

    final isDark = Theme.of(context).brightness == Brightness.dark;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 18),
          duration: const Duration(milliseconds: 2500),
          padding: EdgeInsets.zero,
          content: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF283125) : const Color(0xFFF4F7EE),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: const Color(0xFF78935F).withValues(alpha: 0.72),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: const BoxDecoration(
                    color: Color(0xFF708A56),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    selected.isEmpty
                        ? 'Guardado correctamente'
                        : 'Libros guardados correctamente a ${list.name}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.merriweather(
                      color: isDark
                          ? const Color(0xFFE7EEDC)
                          : const Color(0xFF3F4F33),
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(
                  Icons.playlist_add_check_rounded,
                  color: AppColors.gold.withValues(alpha: 0.76),
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      );
  }

  Future<void> _showEditListSheet(int index) async {
    final updated = await PersonalListDialogs.showEditListSheet(
      context: context,
      list: _personalLists[index],
    );

    if (updated == null || !mounted) {
      return;
    }

    setState(() {
      _personalLists[index] = updated;
    });
  }

  Future<void> _showPersonalListDetail(int index) async {
    if (_blockGuestAction()) return;

    await PersonalListDialogs.showListDetail(
      context: context,
      list: _personalLists[index],
      books: widget.books,
    );
  }

  Future<void> _showLibraryOptions(VoidCallback? onImport) async {
    // Import EPUB was previously available to guests as a local operation.
    // Keep it available here; account-specific actions remain guarded.
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.58),
      isScrollControlled: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Container(
              padding: const EdgeInsets.fromLTRB(18, 9, 18, 22),
              decoration: BoxDecoration(
                color: AppColors.backgroundOf(context),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(26),
                ),
                border: Border(
                  top: BorderSide(
                    color: AppColors.gold.withValues(alpha: 0.35),
                  ),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.deepOf(context),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'OPCIONES DE BIBLIOTECA',
                            style: GoogleFonts.cinzel(
                              color: AppColors.textPrimaryOf(context),
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                        Text(
                          '✦',
                          style: TextStyle(
                            color: AppColors.goldOf(context),
                            fontSize: 17,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 15),
                    _libraryOptionTile(
                      icon: Icons.file_open_outlined,
                      title: 'Importar libro .epub',
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: onImport == null
                          ? null
                          : () {
                              Navigator.of(sheetContext).pop();
                              // Run the existing EPUB import action; keep the picker,
                              // validations and local-only storage unchanged.
                              onImport();
                            },
                    ),
                    if (!widget.isGuest) ...[
                      const SizedBox(height: 8),
                      _libraryOptionTile(
                        icon: Icons.menu_book_rounded,
                        title: 'Registra tu libro físico',
                        highlighted: true,
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap:
                            widget.syncController?.canWrite == true &&
                                widget.onAddBook != null
                            ? () {
                                Navigator.of(sheetContext).pop();
                                Future<void>.delayed(
                                  const Duration(milliseconds: 180),
                                  widget.onAddBook!,
                                );
                              }
                            : null,
                      ),
                      const SizedBox(height: 8),
                      _libraryOptionTile(
                        icon: Icons.add_box_outlined,
                        title: 'Crear lista',
                        highlighted: true,
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          Future<void>.delayed(
                            const Duration(milliseconds: 180),
                            _showCreateListSheet,
                          );
                        },
                      ),
                      const SizedBox(height: 8),
                      _libraryOptionTile(
                        icon: Icons.download_outlined,
                        title: 'Exportar mi biblioteca',
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          Future<void>.delayed(
                            const Duration(milliseconds: 160),
                            _showExportLibraryDialog,
                          );
                        },
                      ),
                      const SizedBox(height: 8),
                      _libraryOptionTile(
                        icon: Icons.ios_share_outlined,
                        title: 'Exportar mi lista',
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          Future<void>.delayed(
                            const Duration(milliseconds: 160),
                            _showExportListDialog,
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _libraryOptionTile({
    required IconData icon,
    required String title,
    required Widget trailing,
    required VoidCallback? onTap,
    bool highlighted = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: highlighted
              ? AppColors.goldOf(context).withValues(alpha: 0.14)
              : AppColors.surfaceOf(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: AppColors.goldOf(context)
                .withValues(alpha: highlighted ? 0.70 : 0.42),
          ),
        ),
        child: Row(
          children: [
            Icon(icon, color: AppColors.deepOf(context), size: 20),
            const SizedBox(width: 11),
            Expanded(
              child: Text(
                title,
                style: GoogleFonts.inter(
                  color: AppColors.textPrimaryOf(context),
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            IconTheme(
              data: IconThemeData(
                color: AppColors.textPrimaryOf(context),
                size: 20,
              ),
              child: trailing,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showExportLibraryDialog() async {
    if (_blockGuestAction()) return;

    final total = _booksInLibrary.length + _epubBooks.length;
    final reading = _count(BookStatus.leyendo);
    final pending = _count(BookStatus.porLeer);
    final read = _count(BookStatus.leido);

    await LibraryExportDialogs.showLibraryShareDialog(
      context: context,
      barrierLabel: 'Exportar biblioteca',
      eyebrow: 'EXPORTAR MI BIBLIOTECA',
      title: '¿Dónde deseas compartir?',
      summaryTitle: 'Se exportarán estos libros:',
      summaryMain:
          '$total ${total == 1 ? 'libro en tu biblioteca' : 'libros en tu biblioteca'}',
      summaryDetail: '$read leídos · $reading leyendo · $pending por leer',
      linkText:
          'Capítulo 0 · Mi biblioteca · $total libros · $read leídos · $reading leyendo · $pending por leer',
    );
  }

  Future<void> _showExportListDialog() async {
    if (_blockGuestAction()) return;

    await LibraryExportDialogs.showListSelector(
      context: context,
      lists: _personalLists,
    );
  }

  Future<void> _showCreateListSheet() async {
    if (_blockGuestAction()) return;

    final list = await PersonalListDialogs.showCreateListSheet(
      context: context,
    );

    if (list == null || !mounted) {
      return;
    }

    setState(() {
      _personalLists.add(list);
      _view = 'listas';
    });
  }

  Future<bool> _removeBook(LibraryBook book) async {
    if (_blockGuestAction()) return false;
    final removed = await widget.onRemoveBook?.call(context, book.id) ?? false;
    if (removed && mounted) {
      setState(() {
        for (var i = 0; i < _personalLists.length; i++) {
          final list = _personalLists[i];
          _personalLists[i] = list.copyWith(
            bookIds: list.bookIds.where((id) => id != book.id).toList(),
          );
        }
      });
    }
    return removed;
  }

  Future<void> _openBookDetail(LibraryBook book) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LibraryBookDetailScreen(
          socialApi: widget.socialApi,
          book: book,
          readStatus: () => widget.statuses[book.id],
          readProgress: () => widget.progresses[book.id] ?? 0,
          onRemove: widget.onRemoveBook == null
              ? null
              : () => _removeBook(book),
          onRead: () =>
              widget.onReadBook?.call(context, book.id) ?? Future<int?>.value(),
          currentUsername: widget.currentUsername,
          initialReview: widget.reviews[book.id],
          initiallyFavorite: widget.favorites.contains(book.id),
          status: widget.statuses[book.id],
          progress: widget.progresses[book.id] ?? 0,
          onReviewSaved: (review) {
            widget.onReviewSaved(book.id, review);
            setState(() {});
          },
          onToggleFavorite: () {
            widget.onToggleFavorite(book.id);
            setState(() {});
          },
          onOpenOwnProfile: widget.onOpenProfile,
          onStatusChanged: (status) async {
            await widget.onStatusChanged(book.id, status);
            if (mounted) setState(() {});
          },
          onProgressChanged: (progress) async {
            await widget.onProgressChanged(book.id, progress);
            if (mounted) setState(() {});
          },
        ),
      ),
    );
    _invalidateCardReview(book.id);
  }

  Future<void> _openReviewEditor(LibraryBook book) async {
    if (_blockGuestAction() || _openingReview) return;
    final api = widget.socialApi;
    final uid = api?.auth.currentUser?.uid;
    if (api == null || uid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Inicia sesión para calificar el libro.')),
      );
      return;
    }
    _openingReview = true;
    try {
      final target = await SocialBookResolver(
        api,
        expectedUid: uid,
      ).fromLibrary(book);
      final repository = SocialApiRepository(api, expectedUid: uid);
      final own = await repository.ownReview(target);
      if (!mounted ||
          widget.socialApi != api ||
          api.auth.currentUser?.uid != uid) {
        return;
      }
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => LibraryReviewDialog(
          initial: own == null
              ? null
              : BookReview(
                  rating: own.rating,
                  text: own.reviewText ?? '',
                  isPublic: own.visibility == ReviewVisibility.public,
                ),
          bookTitle: book.title,
          onSave: (_) {},
          onlyMe: own?.visibility == ReviewVisibility.private,
          onSaveReal: (review) async {
            if (api.auth.currentUser?.uid != uid) {
              throw ApiFailure.forStatus(401);
            }
            await repository.saveReview(
              target,
              rating: review.rating,
              reviewText: review.text,
              visibility: review.isPublic
                  ? ReviewVisibility.public
                  : own?.visibility == ReviewVisibility.private
                  ? ReviewVisibility.private
                  : ReviewVisibility.anonymous,
            );
          },
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is ApiFailure
                  ? error.message
                  : 'No pudimos cargar tu reseña.',
            ),
          ),
        );
      }
    } finally {
      _openingReview = false;
      _invalidateCardReview(book.id);
    }
  }
}
