import '../../../../core/widgets/literary_cover.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_colors.dart';
import '../../models/book_review.dart';
import '../../models/book_status.dart';
import '../../models/library_book.dart';
import '../../../../core/network/api_client.dart';
import '../../../social/presentation/controllers/book_comments_controller.dart';
import '../../../social/models/social_comment.dart';
import '../../../social/models/social_review.dart';
import '../../../social/presentation/controllers/book_reviews_controller.dart';
import '../widgets/reading_status_field.dart';

class LibraryBookDetailScreen extends StatefulWidget {
  const LibraryBookDetailScreen({
    super.key,
    this.socialApi,
    this.onRead,
    this.onRemove,
    this.readStatus,
    this.readProgress,
    required this.book,
    required this.currentUsername,
    required this.initialReview,
    required this.initiallyFavorite,
    required this.status,
    required this.progress,
    required this.onReviewSaved,
    required this.onToggleFavorite,
    required this.onOpenOwnProfile,
    required this.onStatusChanged,
    required this.onProgressChanged,
  });

  final ApiClient? socialApi;
  final Future<int?> Function()? onRead;
  final Future<bool> Function()? onRemove;
  final BookStatus? Function()? readStatus;
  final int Function()? readProgress;

  final LibraryBook book;
  final String currentUsername;
  final BookReview? initialReview;
  final bool initiallyFavorite;
  final BookStatus? status;
  final int progress;

  final ValueChanged<BookReview> onReviewSaved;
  final VoidCallback onToggleFavorite;
  final VoidCallback onOpenOwnProfile;
  final FutureOr<void> Function(BookStatus) onStatusChanged;
  final FutureOr<void> Function(int) onProgressChanged;

  @override
  State<LibraryBookDetailScreen> createState() =>
      _LibraryBookDetailScreenState();
}

class _LibraryBookDetailScreenState extends State<LibraryBookDetailScreen> {
  final ScrollController _scrollController = ScrollController();
  final Map<int, TextEditingController> _replyControllers = {};
  final Map<int, Map<String, dynamic>> _commentUi = {};
  BookCommentsController? _social;

  void _socialChanged() {
    if (mounted) setState(() {});
  }

  bool _allowCommentAction() {
    if (_social == null) {
      _commentMessage('Los comentarios no están disponibles para este libro.');
      return false;
    }
    return !_social!.busy;
  }

  void _commentMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Map<String, dynamic> _commentData(SocialComment item) => {
    ..._commentUi.putIfAbsent(item.id, () => {
      'replying': false, 'repliesExpanded': false, 'replyPublic': true,
    }),
    'user': item.username ?? 'Comentario eliminado',
    'text': item.content ?? 'Comentario no disponible.',
    'likes': item.likeCount,
    'liked': item.likedByMe,
  };

  final TextEditingController _reviewController = TextEditingController();

  bool _compactHeader = false;
  bool _favorite = false;

  late BookStatus? _status;
  late int _progress;

  BookReviewsController? _reviews;
  bool _hasReview = false;
  bool _reviewEditorOpen = false;
  bool _reviewIsPublic = true;
  bool _draftReviewIsPublic = true;

  int _rating = 5;
  int _draftRating = 5;

  String _reviewText = '';

  Color get _background => AppColors.backgroundOf(context);
  Color get _surface => AppColors.surfaceOf(context);
  Color get _textPrimary => AppColors.textPrimaryOf(context);
  Color get _textSecondary => AppColors.textSecondaryOf(context);
  Color get _gold => AppColors.goldOf(context);
  Color get _accent => AppColors.accentOf(context);
  Color get _deep => AppColors.deepOf(context);

  String get _title => widget.book.title;
  String get _author => widget.book.author;
  String get _authorHandle => widget.book.authorHandle ?? '';
  String get _genre => widget.book.genre;
  String get _cover => widget.book.cover;
  String get _synopsis => widget.book.synopsis;
  String get _isbn => widget.book.isbn;
  int get _year => widget.book.year;
  bool get _isFree => widget.book.isFree;

  String get _bookRatingLabel {
    final summary = _reviews?.summary;
    if (summary == null) return 'Sin datos';
    return summary.ratingCount == 0 ? 'Sin valorar' : summary.averageRating.toStringAsFixed(1);
  }

  String get _ratingCountLabel {
    final summary = _reviews?.summary;
    return summary == null ? 'Sin datos de valoraciones' : '${summary.ratingCount} valoraciones';
  }
  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
    final api = widget.socialApi;
    final uid = api?.auth.currentUser?.uid;
    if (api != null && uid != null && uid.isNotEmpty) {
      _social = BookCommentsController.library(api, expectedUid: uid, book: widget.book)
        ..addListener(_socialChanged);
      unawaited(_social!.refresh());
      _reviews = BookReviewsController.library(api, expectedUid: uid, book: widget.book)
        ..addListener(_reviewsChanged);
      unawaited(_reviews!.refresh());
    }

    _favorite = widget.initiallyFavorite;
    _status = widget.status;
    _progress = widget.progress;

  }

  void _reviewsChanged() {
    if (!mounted) return;
    final own = _reviews?.ownReview;
    setState(() {
      _hasReview = own != null;
      _rating = own?.rating ?? 5;
      _reviewIsPublic = own?.visibility == ReviewVisibility.public || own == null;
      _reviewText = own?.reviewText ?? '';
    });
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_handleScroll)
      ..dispose();

    for (final controller in _replyControllers.values) {
      controller.dispose();
    }

    _social?.removeListener(_socialChanged);
    _social?.dispose();
    _reviews?.removeListener(_reviewsChanged);
    _reviews?.dispose();
    _reviewController.dispose();

    super.dispose();
  }

  void _handleScroll() {
    final compact = _scrollController.offset > 185;

    if (compact != _compactHeader && mounted) {
      setState(() {
        _compactHeader = compact;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      body: Stack(
        children: [
          CustomScrollView(
            controller: _scrollController,
            slivers: [
              SliverToBoxAdapter(
                child: _buildHero(),
              ),
              SliverToBoxAdapter(
                child: _buildContent(),
              ),
            ],
          ),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: _compactHeader
                ? _buildCompactHeader()
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  Widget _buildHero() {
    return SizedBox(
      height: 285,
      child: Stack(
        fit: StackFit.expand,
        children: [
          LiteraryCover(reference: _cover, title: widget.book.title, author: widget.book.author, identity: 'detail:$_cover', radius: 0),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.05),
                  Colors.black.withValues(alpha: 0.22),
                  Colors.black.withValues(alpha: 0.76),
                ],
                stops: const [0.10, 0.48, 1],
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      TextButton.icon(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(
                          Icons.arrow_back_rounded,
                          size: 17,
                        ),
                        label: const Text('Volver atrás'),
                        style: TextButton.styleFrom(
                          foregroundColor: _accent,
                          padding: EdgeInsets.zero,
                          textStyle: GoogleFonts.inter(
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const Spacer(),
                      _heroMenuButton(),
                    ],
                  ),
                  const SizedBox(height: 5),
                  _favoriteButton(),
                  const Spacer(),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 5,
                              children: [
                                _heroTag(_genre.toUpperCase()),
                                _heroTag('LIBRO', dark: true),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _title,
                              style: GoogleFonts.merriweather(
                                color: const Color(0xFFF9F1E5),
                                fontSize: 21,
                                fontWeight: FontWeight.w700,
                                height: 1.12,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Row(
                              children: [
                                Text(
                                  'por ',
                                  style: GoogleFonts.inter(
                                    color: const Color(0xFFEADFCB),
                                    fontSize: 8,
                                  ),
                                ),
                                Flexible(
                                  child: Text(
                                    _authorHandle.isEmpty
                                        ? _author
                                        : _authorHandle,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      color: _gold,
                                      fontSize: 8,
                                      fontWeight: FontWeight.w700,
                                      decoration: TextDecoration.underline,
                                      decorationColor: _gold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      InkWell(
                        onTap: () => _showShareDialog(context),
                        customBorder: const CircleBorder(),
                        child: Container(
                          width: 39,
                          height: 39,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.black.withValues(alpha: 0.20),
                            border: Border.all(
                              color: _gold.withValues(alpha: 0.78),
                            ),
                          ),
                          child: Icon(
                            Icons.share_outlined,
                            color: _gold,
                            size: 17,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            right: 16,
            top: 64,
            child: Text(
              _year > 0 ? 'PUBLICADO · $_year' : 'FECHA NO DISPONIBLE',
              style: GoogleFonts.inter(
                color: const Color(0xFFF3E6D1),
                fontSize: 6.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.7,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactHeader() {
    return Material(
      key: const ValueKey('compact-book-header'),
      elevation: 6,
      color: _deep,
      shadowColor: Colors.black.withValues(alpha: 0.20),
      child: SafeArea(
        bottom: false,
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              InkWell(
                onTap: () => Navigator.of(context).pop(),
                customBorder: const CircleBorder(),
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: _gold.withValues(alpha: 0.55),
                    ),
                  ),
                  child: Icon(
                    Icons.arrow_back_rounded,
                    color: _gold,
                    size: 16,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.merriweather(
                        color: const Color(0xFFF7EFE3),
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _authorHandle.isEmpty ? _author : _authorHandle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        color: _gold,
                        fontSize: 6.5,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '· LIBRO',
                style: GoogleFonts.inter(
                  color: _gold,
                  fontSize: 6.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent() {
    return Container(
      color: _background,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('SINOPSIS'),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.only(left: 12),
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(
                  color: _gold,
                  width: 2,
                ),
              ),
            ),
            child: Text(
              _synopsis.trim().isEmpty ? 'Sin sinopsis disponible' : _synopsis,
              style: GoogleFonts.merriweather(
                color: _textPrimary,
                fontSize: 10.5,
                height: 1.65,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Divider(
            color: _gold.withValues(alpha: 0.26),
            height: 1,
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.star_rounded,
                color: _gold,
                size: 13,
              ),
              const SizedBox(width: 3),
              Text(
                _bookRatingLabel,
                style: GoogleFonts.inter(
                  color: _textPrimary,
                  fontSize: 8,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '·',
                style: GoogleFonts.inter(
                  color: _textSecondary,
                  fontSize: 8,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                _ratingCountLabel,
                style: GoogleFonts.inter(
                  color: _textSecondary,
                  fontSize: 8,
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          Divider(
            color: _gold.withValues(alpha: 0.26),
            height: 1,
          ),
          const SizedBox(height: 18),
          _sectionTitle('INFORMACIÓN DEL LIBRO'),
          const SizedBox(height: 11),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: _gold.withValues(alpha: 0.28),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              children: [
                _infoRow('Autor', _author),
                _infoRow('Publicación', _year > 0 ? '$_year' : 'No disponible'),
                _infoRow('ISBN', _isbn),
                if (widget.book.googleBooks case final Map<String,dynamic> metadata) ...[
                  _infoRow('Subtítulo', (metadata['subtitle'] ?? 'No disponible').toString()),
                  _infoRow('Autores', (metadata['authors'] as List? ?? []).join(', ')),
                  _infoRow('Editorial', (metadata['publisher'] ?? 'No disponible').toString()),
                  _infoRow('Fecha', (metadata['publishedDate'] ?? 'No disponible').toString()),
                  _infoRow('Páginas', (metadata['pageCount'] ?? 'No disponible').toString()),
                  _infoRow('Categorías', (metadata['categories'] as List? ?? []).join(', ')),
                  _infoRow('Idioma', (metadata['language'] ?? 'No disponible').toString()),
                  _infoRow('Identificadores', (metadata['identifiers'] as Map? ?? {}).entries.map((e) => '${e.key}: ${e.value}').join(' · ')),
                  _infoRow('Fuente', 'Google Books'),
                ],
                _infoRow(
                  'Disponibilidad',
                  _isFree ? 'Gratis' : 'Lectura no disponible en la app',
                  valueColor: _isFree
                      ? const Color(0xFF2F7C39)
                      : _textPrimary,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(child: _sectionTitle('COMENTARIOS DE LA COMUNIDAD', flexibleText: true)),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () {
                  if (_allowCommentAction()) _showCommentEditor();
                },
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 12),
                label: const Text('Comentar'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _accent,
                  backgroundColor: _accent.withValues(alpha: 0.035),
                  side: BorderSide(color: _gold.withValues(alpha: 0.45)),
                  minimumSize: const Size(0, 30),
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                  textStyle: GoogleFonts.inter(fontSize: 8, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          if (_social?.busy == true) LinearProgressIndicator(color: _accent, backgroundColor: _gold.withValues(alpha: 0.16), minHeight: 2),
          if (_social?.error != null)
            TextButton(onPressed: () => _social?.refresh(), child: Text('${_social!.error} Reintentar', style: GoogleFonts.inter(color: _accent, fontSize: 7))),
          if (_social == null)
            Text('Comentarios no disponibles.', style: GoogleFonts.inter(color: _textSecondary, fontSize: 7)),
          if (_social?.loaded == true && _social!.roots.isEmpty)
            Text('Aún no hay comentarios.', style: GoogleFonts.inter(color: _textSecondary, fontSize: 7)),
          ...(_social?.roots ?? const <SocialComment>[]).map(
            (item) => Padding(
              key: ValueKey(item.id),
              padding: const EdgeInsets.only(bottom: 9),
              child: _commentCard(item),
            ),
          ),
          const SizedBox(height: 15),
          _buildLibraryStatusAction(),
          const SizedBox(height: 18),
          Divider(
            color: _gold.withValues(alpha: 0.28),
          ),
          const SizedBox(height: 10),
          _sectionTitle('TU RESEÑA'),
          const SizedBox(height: 11),
          _buildReviewSection(),
          const SizedBox(height: 30),
          Center(
            child: Column(
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 24,
                      height: 1,
                      color: _gold.withValues(alpha: 0.35),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '✦',
                      style: TextStyle(
                        color: _gold.withValues(alpha: 0.55),
                        fontSize: 8,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: 24,
                      height: 1,
                      color: _gold.withValues(alpha: 0.35),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'CAPÍTULO 0',
                  style: GoogleFonts.cinzel(
                    color: _textSecondary,
                    fontSize: 7,
                    letterSpacing: 1.1,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openReading() async {
    final progress = await widget.onRead?.call();
    if (!mounted || progress == null) return;
    setState(() {
      _progress = progress;
      _status = widget.readStatus?.call() ?? widget.status;
    });
  }

  Widget _buildLibraryStatusAction() {
    final isRead = _status == BookStatus.leido;
    final statusLabel = isRead
        ? 'Leído'
        : _status == BookStatus.porLeer ? 'Por leer' : 'Leyendo';
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final removeColor = isDark ? const Color(0xFFD4A39E) : const Color(0xFF96635D);
    final readLabel = _isFree
        ? (isRead ? 'Abrir libro' : (_status ?? BookStatus.porLeer).readingActionLabel)
        : 'Registrar lectura';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle('MI LECTURA'),
        const SizedBox(height: 11),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: _gold.withValues(alpha: 0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_isFree) ...[
                Text('Disponible para leer en Capítulo 0',
                  style: GoogleFonts.inter(color: _textSecondary, fontSize: 9)),
                const SizedBox(height: 10),
              ],
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('ESTADO DE LECTURA', style: GoogleFonts.inter(
                          color: _textSecondary, fontSize: 7,
                          fontWeight: FontWeight.w600, letterSpacing: 0.6)),
                        const SizedBox(height: 5),
                        Text(statusLabel, style: GoogleFonts.merriweather(
                          color: _textPrimary, fontSize: 11, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('PROGRESO', style: GoogleFonts.inter(
                        color: _textSecondary, fontSize: 7,
                        fontWeight: FontWeight.w600, letterSpacing: 0.6)),
                      const SizedBox(height: 3),
                      Text('$_progress%', style: GoogleFonts.cinzel(
                        color: _textPrimary, fontSize: 15, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: _progress / 100,
                  minHeight: 7,
                  color: _gold,
                  backgroundColor: _gold.withValues(alpha: 0.18),
                ),
              ),
              ReadingStatusField(compact: true, status: _status ?? BookStatus.porLeer, onChanged: (status) async {
                await widget.onStatusChanged(status);
                if (!mounted) return;
                setState(() {
                  _status = widget.readStatus?.call() ?? status;
                  _progress = widget.readProgress?.call() ?? (status == BookStatus.porLeer ? 0
                    : status == BookStatus.leido ? 100 : _progress.clamp(0, 99));
                });
              }),
              FilledButton.icon(
                onPressed: widget.onRead == null ? null : _openReading,
                icon: const Icon(Icons.auto_stories_outlined, size: 17),
                label: Text(readLabel),
                style: FilledButton.styleFrom(
                  backgroundColor: _accent,
                  foregroundColor: _background,
                  minimumSize: const Size(0, 46),
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700),
                ),
              ),
              if (widget.onRemove != null) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    final removed = await widget.onRemove!();
                    if (removed && mounted) Navigator.of(context).pop();
                  },
                  icon: const Icon(Icons.remove_circle_outline, size: 15),
                  label: const Text('Eliminar de Mi Biblioteca'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: removeColor,
                    side: BorderSide(color: removeColor.withValues(alpha: 0.32)),
                    backgroundColor: removeColor.withValues(alpha: 0.045),
                    minimumSize: const Size(0, 40),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _sectionTitle(String text, {bool flexibleText = false}) {
    final heading = Text(
      text,
      style: GoogleFonts.cinzel(
        color: _textPrimary,
        fontSize: 9.5,
        fontWeight: FontWeight.w700,
      ),
    );
    return Row(
      children: [
        if (flexibleText) Flexible(flex: 5, child: heading) else heading,
        const SizedBox(width: 9),
        Expanded(
          child: Container(
            height: 1,
            color: _gold.withValues(alpha: 0.30),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '◆',
          style: TextStyle(
            color: _gold,
            fontSize: 7,
          ),
        ),
      ],
    );
  }

  Widget _heroTag(String text, {bool dark = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 7,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: dark
            ? Colors.black.withValues(alpha: 0.42)
            : const Color(0xFF8E5F22).withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(
          color: _gold.withValues(alpha: 0.65),
        ),
      ),
      child: Text(
        text,
        style: GoogleFonts.inter(
          color: const Color(0xFFF8EAD4),
          fontSize: 5.8,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.45,
        ),
      ),
    );
  }

  Widget _favoriteButton() {
    return InkWell(
      onTap: () {
        widget.onToggleFavorite();

        setState(() {
          _favorite = !_favorite;
        });
      },
      borderRadius: BorderRadius.circular(99),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 9,
          vertical: 6,
        ),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.28),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(
            color: _gold.withValues(alpha: 0.75),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _favorite
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              color: _gold,
              size: 12,
            ),
            const SizedBox(width: 5),
            Text(
              'Favoritos',
              style: GoogleFonts.inter(
                color: const Color(0xFFF7EAD7),
                fontSize: 7,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _heroMenuButton() {
    return InkWell(
      onTap: () => _showReportMenu(context),
      borderRadius: BorderRadius.circular(9),
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: _surface.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: _gold.withValues(alpha: 0.42),
          ),
        ),
        child: Icon(
          Icons.more_vert_rounded,
          color: _textPrimary,
          size: 18,
        ),
      ),
    );
  }

  Widget _infoRow(
    String label,
    String value, {
    Color? valueColor,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 78,
            child: Text(
              '$label:',
              style: GoogleFonts.inter(
                color: _textSecondary,
                fontSize: 7.5,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value.trim().isEmpty ? 'No disponible' : value,
              style: GoogleFonts.inter(
                color: valueColor ?? _textPrimary,
                fontSize: 7.5,
                fontWeight: valueColor != null
                    ? FontWeight.w700
                    : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _commentCard(SocialComment item) {
    final comment = _commentData(item);
    final ui = _commentUi[item.id]!;
    final liked = comment['liked'] as bool;
    final replying = comment['replying'] as bool;
    final repliesExpanded = comment['repliesExpanded'] as bool;
    final replies = _social!.repliesTo(item.id);
    final replyPublic = comment['replyPublic'] as bool;
    final controller = _replyControllers.putIfAbsent(item.id, TextEditingController.new);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(11, 9, 9, 9),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _gold.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  comment['user'] as String,
                  style: GoogleFonts.inter(
                    color: _accent,
                    fontSize: 6.8,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              InkWell(
                onTap: () {
                  if (!_allowCommentAction() || item.deleted) return;
                  _showCommentMenu(item);
                },
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: _background,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _gold.withValues(alpha: 0.28)),
                  ),
                  child: Icon(
                    Icons.more_vert_rounded,
                    size: 15,
                    color: _textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            comment['text'] as String,
            style: GoogleFonts.merriweather(
              color: _textPrimary,
              fontSize: 7.8,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              InkWell(
                onTap: () {
                  if (!_allowCommentAction() || item.deleted) return;
                  unawaited(_social!.setLiked(item.id, !liked));
                },
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 2,
                    vertical: 4,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        liked
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        size: 11,
                        color: liked ? _accent : _textSecondary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${comment['likes']} Me gusta',
                        style: GoogleFonts.inter(
                          fontSize: 6.3,
                          fontWeight: liked ? FontWeight.w700 : FontWeight.w500,
                          color: liked ? _accent : _textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 15),
              InkWell(
                onTap: () {
                  if (!_allowCommentAction() || item.deleted) return;

                  setState(() {
                    ui['replying'] = !replying;
                  });
                },
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 2,
                    vertical: 4,
                  ),
                  child: Text(
                    'Responder',
                    style: GoogleFonts.inter(
                      fontSize: 6.3,
                      fontWeight: FontWeight.w700,
                      color: _accent,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (replies.isNotEmpty) ...[
            const SizedBox(height: 4),
            InkWell(
              onTap: () {
                setState(() {
                  ui['repliesExpanded'] = !repliesExpanded;
                });
              },
              child: Text(
                repliesExpanded
                    ? 'Ocultar respuestas (${replies.length})'
                    : 'Ver respuestas (${replies.length})',
                style: GoogleFonts.inter(
                  fontSize: 6.2,
                  fontWeight: FontWeight.w700,
                  color: _textSecondary,
                ),
              ),
            ),
          ],
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: replying && !item.deleted
                ? Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: _background,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _gold.withValues(alpha: 0.20),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextField(
                            controller: controller,
                            maxLength: 300,
                            minLines: 2,
                            maxLines: 4,
                            style: GoogleFonts.inter(
                              color: _textPrimary,
                              fontSize: 7,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Responder a ${comment['user']}...',
                              counterText: '',
                              hintStyle: GoogleFonts.inter(
                                color: _textSecondary,
                                fontSize: 6.7,
                              ),
                              filled: true,
                              fillColor: _surface,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(9),
                                borderSide: BorderSide(
                                  color: _gold.withValues(alpha: 0.26),
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(9),
                                borderSide: BorderSide(color: _gold),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'PRIVACIDAD DE LA RESPUESTA',
                            style: GoogleFonts.cinzel(
                              color: _textPrimary,
                              fontSize: 6.4,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            height: 32,
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: _surface,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: _gold.withValues(alpha: 0.24),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: InkWell(
                                    onTap: () {
                                      setState(() {
                                        ui['replyPublic'] = true;
                                      });
                                    },
                                    borderRadius: BorderRadius.circular(6),
                                    child: AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 180,
                                      ),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: replyPublic
                                            ? _deep
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        '🌐 Pública',
                                        style: GoogleFonts.inter(
                                          fontSize: 6.4,
                                          fontWeight: FontWeight.w700,
                                          color: replyPublic
                                              ? AppColors.background
                                              : _textPrimary,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: InkWell(
                                    onTap: () {
                                      setState(() {
                                        ui['replyPublic'] = false;
                                      });
                                    },
                                    borderRadius: BorderRadius.circular(6),
                                    child: AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 180,
                                      ),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: !replyPublic
                                            ? _deep
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        '🔒 Privada',
                                        style: GoogleFonts.inter(
                                          fontSize: 6.4,
                                          fontWeight: FontWeight.w700,
                                          color: !replyPublic
                                              ? AppColors.background
                                              : _textPrimary,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerRight,
                            child: SizedBox(
                              height: 34,
                              child: FilledButton(
                                onPressed: () async {
                                  if (!_allowCommentAction() || item.deleted) return;
                                  final reply = controller.text.trim();
                                  if (reply.isEmpty) return;
                                  final saved = await _social!.publish(reply, anonymous: !replyPublic, parentId: item.id);
                                  if (!mounted || !saved) return;
                                  setState(() {
                                    ui['replying'] = false;
                                    ui['repliesExpanded'] = true;
                                    ui['replyPublic'] = true;
                                    controller.clear();
                                  });
                                },
                                style: FilledButton.styleFrom(
                                  backgroundColor: _accent,
                                  foregroundColor: AppColors.background,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                ),
                                child: Text(
                                  'Responder',
                                  style: GoogleFonts.inter(
                                    fontSize: 6.6,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: repliesExpanded && replies.isNotEmpty
                ? Padding(
                    padding: const EdgeInsets.only(top: 8, left: 12),
                    child: Column(
                      children: replies.map((reply) {
                        final isPublic = !reply.anonymous;
                        final replyText = reply.content ?? 'Comentario no disponible.';

                        return Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: _background,
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(
                              color: _gold.withValues(alpha: 0.16),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      reply.username ?? 'Comentario eliminado',
                                      style: GoogleFonts.inter(
                                        color: _accent,
                                        fontSize: 6.2,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    isPublic ? '🌐 Pública' : '🔒 Privada',
                                    style: GoogleFonts.inter(
                                      color: _textSecondary,
                                      fontSize: 5.6,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                replyText,
                                style: GoogleFonts.merriweather(
                                  color: _textPrimary,
                                  fontSize: 6.8,
                                  height: 1.4,
                                ),
                              ),
                              if (!reply.deleted) Row(
                                children: [
                                  InkWell(
                                    onTap: () { if (_allowCommentAction()) unawaited(_social!.setLiked(reply.id, !reply.likedByMe)); },
                                    child: Text('${reply.likeCount} Me gusta', style: GoogleFonts.inter(fontSize: 6.3, color: reply.likedByMe ? _accent : _textSecondary)),
                                  ),
                                  const SizedBox(width: 12),
                                  InkWell(onTap: () { if (_allowCommentAction()) _showCommentEditor(parentId: reply.id); }, child: Text('Responder', style: GoogleFonts.inter(fontSize: 6.3, color: _accent))),
                                  const Spacer(),
                                  InkWell(onTap: () { if (_allowCommentAction()) _showCommentMenu(reply); }, child: Icon(Icons.more_vert_rounded, size: 15, color: _textSecondary)),
                                ],
                              ),
                              ..._social!.repliesTo(reply.id).map((nested) => Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: _commentCard(nested),
                              )),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  Widget _commentMenuAction(IconData icon, String label, VoidCallback action) => InkWell(
    onTap: action,
    borderRadius: BorderRadius.circular(12),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
      child: Row(children: [Icon(icon, size: 14, color: _accent), const SizedBox(width: 8), Text(label, style: GoogleFonts.inter(fontSize: 7.4, fontWeight: FontWeight.w700, color: _accent))]),
    ),
  );

  // Visual conventions reused from the original report and review editors.
  Widget _socialDialog(BuildContext dialogContext, {required String title, required Widget content, required List<Widget> actions}) {
    return SafeArea(
      child: AnimatedPadding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(dialogContext).viewInsets.bottom),
        duration: const Duration(milliseconds: 180),
        child: Center(
        child: Material(
          color: Colors.transparent,
          child: Container(
            width: MediaQuery.of(dialogContext).size.width * 0.84,
            constraints: const BoxConstraints(maxWidth: 380),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: _gold.withValues(alpha: 0.28)),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 24, offset: const Offset(0, 10))],
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(title, style: GoogleFonts.merriweather(fontSize: 13.5, fontWeight: FontWeight.w700, color: _textPrimary)),
                  const SizedBox(height: 12),
                  content,
                  const SizedBox(height: 12),
                  Row(children: [for (var i = 0; i < actions.length; i++) ...[if (i > 0) const SizedBox(width: 8), Expanded(child: actions[i])]]),
                ],
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }

  Widget _socialDialogMessage(String message) => Text(message, style: GoogleFonts.inter(color: _textSecondary, fontSize: 8, height: 1.45));

  Widget _socialDialogButton({required VoidCallback? onPressed, required Widget child, bool primary = false}) {
    final textStyle = GoogleFonts.inter(fontSize: 7.4, fontWeight: FontWeight.w800);
    return SizedBox(
      height: 36,
      child: primary
          ? FilledButton(onPressed: onPressed, style: FilledButton.styleFrom(backgroundColor: _accent, disabledBackgroundColor: _accent.withValues(alpha: 0.32), foregroundColor: AppColors.background, textStyle: textStyle, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9))), child: child)
          : OutlinedButton(onPressed: onPressed, style: OutlinedButton.styleFrom(foregroundColor: _textPrimary, side: BorderSide(color: _gold.withValues(alpha: 0.34)), textStyle: textStyle, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9))), child: child),
    );
  }

  Future<void> _confirmDeleteComment(SocialComment item) async {
    final confirm = await showDialog<bool>(context: context, builder: (ctx) => _socialDialog(ctx,
      title: 'Eliminar comentario',
      content: _socialDialogMessage('¿Quieres eliminar tu comentario?'),
      actions: [_socialDialogButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')), _socialDialogButton(primary: true, onPressed: () => Navigator.pop(ctx, true), child: const Text('Eliminar'))],
    ));
    if (mounted && confirm == true && _allowCommentAction()) await _social!.delete(item.id);
  }

  Future<void> _showCommentEditor({SocialComment? existing, int? parentId}) async {
    if (!_allowCommentAction()) return;
    var text = existing?.content ?? '';
    var anonymous = existing?.anonymous ?? false;
    var sending = false;
    String? error;
    await showDialog<void>(context: context, barrierDismissible: false, builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) => _socialDialog(ctx,
        title: existing != null ? 'Editar comentario' : parentId != null ? 'Responder' : 'Comentar',
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextFormField(initialValue: text, enabled: !sending, minLines: 2, maxLines: 4, maxLength: 300, onChanged: (value) => text = value,
            style: GoogleFonts.inter(color: _textPrimary, fontSize: 7), decoration: InputDecoration(
              hintText: 'Escribe tu comentario...',
              hintStyle: GoogleFonts.inter(color: _textSecondary, fontSize: 6.7),
              filled: true, fillColor: _background, counterText: '',
              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(9), borderSide: BorderSide(color: _gold.withValues(alpha: 0.26))),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(9), borderSide: BorderSide(color: _gold)),
            )),
          Text('PRIVACIDAD', style: GoogleFonts.cinzel(color: _textPrimary, fontSize: 6.4, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Container(
            height: 32,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _gold.withValues(alpha: 0.24)),
            ),
            child: Row(children: [
              Expanded(child: _reviewPrivacyButton(label: '🌐 Pública', selected: !anonymous, onTap: () { if (!sending) update(() => anonymous = false); })),
              Expanded(child: _reviewPrivacyButton(label: '🔒 Privada', selected: anonymous, onTap: () { if (!sending) update(() => anonymous = true); })),
            ]),
          ),
          if (error != null) _socialDialogMessage(error!),
        ]),
        actions: [
          _socialDialogButton(onPressed: sending ? null : () => Navigator.pop(ctx), child: const Text('Cancelar')),
          _socialDialogButton(primary: true, onPressed: sending ? null : () async {
            if (text.trim().isEmpty) { update(() => error = 'Escribe un comentario.'); return; }
            if (!_allowCommentAction()) return;
            update(() => sending = true);
            final saved = existing == null ? await _social!.publish(text, anonymous: anonymous, parentId: parentId) : await _social!.edit(existing.id, text, anonymous: anonymous);
            if (!ctx.mounted) return;
            if (saved) { Navigator.pop(ctx); } else { update(() { sending = false; error = _social?.error ?? 'No se pudo guardar.'; }); }
          }, child: Text(existing == null ? 'Publicar' : 'Guardar cambios')),
        ],
      ),
    ));
  }

  Future<void> _showCommentMenu(SocialComment item) async {
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Opciones del comentario',
      barrierColor: Colors.black.withValues(alpha: 0.10),
      transitionDuration: const Duration(milliseconds: 140),
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTap: () => Navigator.of(dialogContext).pop(),
                behavior: HitTestBehavior.translucent,
                child: const SizedBox.expand(),
              ),
            ),
            Positioned(
              right: 22,
              top: MediaQuery.of(dialogContext).size.height * 0.58,
              child: Material(
                color: Colors.transparent,
                child: Container(
                  width: 152,
                  decoration: BoxDecoration(
                    color: _surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _gold.withValues(alpha: 0.22)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.14),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: item.ownComment ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _commentMenuAction(Icons.edit_outlined, 'Editar comentario', () {
                        Navigator.of(dialogContext).pop();
                        _showCommentEditor(existing: item);
                      }),
                      _commentMenuAction(Icons.delete_outline, 'Eliminar comentario', () {
                        Navigator.of(dialogContext).pop();
                        _confirmDeleteComment(item);
                      }),
                    ],
                  ) : InkWell(
                    onTap: () {
                      Navigator.of(dialogContext).pop();
                      _showCommentReportDialog(item);
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 13,
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.flag_rounded,
                            size: 14,
                            color: AppColors.accent,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Reportar comentario',
                            style: GoogleFonts.inter(
                              fontSize: 7.4,
                              fontWeight: FontWeight.w700,
                              color: AppColors.accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
      transitionBuilder: (dialogContext, animation, secondaryAnimation, child) {
        return FadeTransition(
          opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
          child: ScaleTransition(
            alignment: Alignment.topRight,
            scale: Tween<double>(begin: 0.96, end: 1).animate(
              CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
            ),
            child: child,
          ),
        );
      },
    );
  }

  Future<void> _showCommentReportDialog(SocialComment item) async {
    final comment = _commentData(item);
    final detailController = TextEditingController();
    final reasons = <String>[
      'Spam o contenido engañoso',
      'Acoso o lenguaje ofensivo',
      'Contenido inapropiado',
      'Otro motivo',
    ];
    String? selectedReason;

    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Reportar comentario',
      barrierColor: Colors.black.withValues(alpha: 0.62),
      transitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return SafeArea(
              child: Center(
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    width: MediaQuery.of(dialogContext).size.width * 0.84,
                    constraints: const BoxConstraints(maxWidth: 380),
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                    decoration: BoxDecoration(
                      color: _surface,
                      borderRadius: BorderRadius.circular(17),
                      border: Border.all(color: _gold.withValues(alpha: 0.28)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.18),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'MODERACIÓN',
                                    style: GoogleFonts.cinzel(
                                      fontSize: 7.2,
                                      fontWeight: FontWeight.w700,
                                      color: _accent,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Reportar comentario',
                                    style: GoogleFonts.merriweather(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: _textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            InkWell(
                              onTap: () => Navigator.of(dialogContext).pop(),
                              customBorder: const CircleBorder(),
                              child: Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: _gold.withValues(alpha: 0.36),
                                  ),
                                ),
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 15,
                                  color: _textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: _background,
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(
                              color: _gold.withValues(alpha: 0.22),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                comment['user'] as String,
                                style: GoogleFonts.inter(
                                  fontSize: 6.6,
                                  fontWeight: FontWeight.w800,
                                  color: _accent,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '“${comment['text']}”',
                                style: GoogleFonts.merriweather(
                                  fontSize: 7,
                                  height: 1.4,
                                  color: _textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        ...reasons.map((reason) {
                          final selected = selectedReason == reason;

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 7),
                            child: InkWell(
                              onTap: () {
                                setDialogState(() {
                                  selectedReason = reason;
                                });
                              },
                              borderRadius: BorderRadius.circular(9),
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? _accent.withValues(alpha: 0.07)
                                      : _background,
                                  borderRadius: BorderRadius.circular(9),
                                  border: Border.all(
                                    color: selected
                                        ? _accent.withValues(alpha: 0.40)
                                        : _gold.withValues(alpha: 0.20),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        reason,
                                        style: GoogleFonts.inter(
                                          fontSize: 7.2,
                                          fontWeight: selected
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          color: _textPrimary,
                                        ),
                                      ),
                                    ),
                                    if (selected)
                                      const Icon(
                                        Icons.check_circle_rounded,
                                        size: 13,
                                        color: AppColors.accent,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                        const SizedBox(height: 5),
                        TextField(
                          controller: detailController,
                          minLines: 2,
                          maxLines: 4,
                          maxLength: 300,
                          style: GoogleFonts.inter(
                            fontSize: 7.2,
                            color: _textPrimary,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Añade un detalle opcional...',
                            counterText: '',
                            filled: true,
                            fillColor: _background,
                            hintStyle: GoogleFonts.inter(
                              fontSize: 7,
                              color: _textSecondary,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 10,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(9),
                              borderSide: BorderSide(
                                color: _gold.withValues(alpha: 0.28),
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(9),
                              borderSide: BorderSide(color: _gold),
                            ),
                          ),
                        ),
                        const SizedBox(height: 9),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: selectedReason == null
                                ? null
                                : () async {
                                    if (!_allowCommentAction()) return;
                                    final reason = '$selectedReason${detailController.text.trim().isEmpty ? '' : ': ${detailController.text.trim()}'}';
                                    final saved = await _social!.report(item.id, reason);
                                    if (!dialogContext.mounted || !saved) return;
                                    Navigator.of(dialogContext).pop();
                                    if (!mounted) return;
                                    _showModerationSuccess(
                                      title: 'Comentario reportado',
                                      message: 'Gracias. El reporte fue registrado para revisión de moderación.',
                                    );
                                  },
                            style: FilledButton.styleFrom(
                              backgroundColor: _accent,
                              disabledBackgroundColor: _accent.withValues(
                                alpha: 0.32,
                              ),
                              foregroundColor: AppColors.background,
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(9),
                              ),
                            ),
                            child: Text(
                              'Enviar reporte',
                              style: GoogleFonts.inter(
                                fontSize: 7.4,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    detailController.dispose();
  }

  Future<void> _showReportMenu(BuildContext pageContext) async {
    await showGeneralDialog<void>(
      context: pageContext,
      barrierDismissible: true,
      barrierLabel: 'Opciones de publicación',
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 140),
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        final media = MediaQuery.of(dialogContext);
        final top = media.padding.top + 54;

        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTap: () => Navigator.of(dialogContext).pop(),
                behavior: HitTestBehavior.translucent,
                child: const SizedBox.expand(),
              ),
            ),
            Positioned(
              top: top,
              right: 18,
              child: Material(
                color: Colors.transparent,
                child: Container(
                  width: 170,
                  decoration: BoxDecoration(
                    color: _surface,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: _gold.withValues(alpha: 0.22),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.12),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: InkWell(
                    onTap: () {
                      Navigator.of(dialogContext).pop();
                      _showBookReportDialog();
                    },
                    borderRadius: BorderRadius.circular(13),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.flag_rounded,
                            size: 15,
                            color: AppColors.accent,
                          ),
                          const SizedBox(width: 9),
                          Text(
                            'Reportar publicación',
                            style: GoogleFonts.inter(
                              fontSize: 8.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
      transitionBuilder: (
        dialogContext,
        animation,
        secondaryAnimation,
        child,
      ) {
        return FadeTransition(
          opacity: CurvedAnimation(
            parent: animation,
            curve: Curves.easeOut,
          ),
          child: ScaleTransition(
            alignment: Alignment.topRight,
            scale: Tween<double>(begin: 0.96, end: 1).animate(
              CurvedAnimation(
                parent: animation,
                curve: Curves.easeOutCubic,
              ),
            ),
            child: child,
          ),
        );
      },
    );
  }

  Future<void> _showBookReportDialog() async {
    final reasons = <String>[
      'Contenido inapropiado',
      'Spam o contenido engañoso',
      'Acoso o lenguaje ofensivo',
      'Otro motivo',
    ];

    final detailController = TextEditingController();
    String? selectedReason;
    var isSending = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: !isSending,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(horizontal: 24),
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxWidth: 390),
                padding: const EdgeInsets.fromLTRB(17, 16, 17, 16),
                decoration: BoxDecoration(
                  color: _surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: _gold.withValues(alpha: 0.30),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.18),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: AbsorbPointer(
                  absorbing: isSending,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: _accent.withValues(alpha: 0.08),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: _accent.withValues(alpha: 0.20),
                              ),
                            ),
                            child: Icon(
                              Icons.flag_rounded,
                              color: _accent,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'MODERACIÓN',
                                  style: GoogleFonts.cinzel(
                                    fontSize: 7.2,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.65,
                                    color: _accent,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Reportar publicación',
                                  style: GoogleFonts.merriweather(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: _textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Selecciona el motivo que mejor describe el problema.',
                                  style: GoogleFonts.inter(
                                    fontSize: 7.5,
                                    height: 1.4,
                                    color: _textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          InkWell(
                            onTap: () =>
                                Navigator.of(dialogContext).pop(),
                            customBorder: const CircleBorder(),
                            child: Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: _gold.withValues(alpha: 0.34),
                                ),
                              ),
                              child: Icon(
                                Icons.close_rounded,
                                size: 15,
                                color: _textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      ...reasons.map((reason) {
                        final selected = selectedReason == reason;

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 7),
                          child: InkWell(
                            onTap: () {
                              setDialogState(() {
                                selectedReason = reason;
                              });
                            },
                            borderRadius: BorderRadius.circular(10),
                            child: AnimatedContainer(
                              duration:
                                  const Duration(milliseconds: 170),
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: selected
                                    ? _accent.withValues(alpha: 0.08)
                                    : _background,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: selected
                                      ? _accent.withValues(alpha: 0.42)
                                      : _gold.withValues(alpha: 0.22),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    selected
                                        ? Icons
                                            .radio_button_checked_rounded
                                        : Icons
                                            .radio_button_unchecked_rounded,
                                    size: 15,
                                    color: selected
                                        ? _accent
                                        : _textSecondary,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      reason,
                                      style: GoogleFonts.inter(
                                        fontSize: 8,
                                        fontWeight: selected
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: _textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                      const SizedBox(height: 5),
                      Text(
                        'DETALLE ADICIONAL · OPCIONAL',
                        style: GoogleFonts.cinzel(
                          fontSize: 6.7,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.45,
                          color: _textSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: detailController,
                        minLines: 2,
                        maxLines: 4,
                        maxLength: 300,
                        style: GoogleFonts.inter(
                          fontSize: 7.5,
                          color: _textPrimary,
                        ),
                        decoration: InputDecoration(
                          hintText:
                              'Cuéntanos brevemente qué ocurrió...',
                          counterText: '',
                          filled: true,
                          fillColor: _background,
                          hintStyle: GoogleFonts.inter(
                            fontSize: 7.2,
                            color: _textSecondary,
                          ),
                          contentPadding:
                              const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 10,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(9),
                            borderSide: BorderSide(
                              color: _gold.withValues(alpha: 0.28),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(9),
                            borderSide: BorderSide(color: _gold),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        height: 40,
                        child: FilledButton(
                          onPressed: selectedReason == null
                              ? null
                              : () async {
                                  setDialogState(() {
                                    isSending = true;
                                  });

                                  await Future<void>.delayed(
                                    const Duration(milliseconds: 1000),
                                  );

                                  if (!dialogContext.mounted) return;
                                  Navigator.of(dialogContext).pop();

                                  if (!mounted) return;
                                  _showModerationSuccess(
                                    title: 'Publicación reportada',
                                    message:
                                        'Gracias. El reporte fue enviado para revisión.',
                                  );
                                },
                          style: FilledButton.styleFrom(
                            backgroundColor: _accent,
                            disabledBackgroundColor: isSending
                                ? Colors.grey.shade600
                                : _accent.withValues(alpha: 0.30),
                            foregroundColor: AppColors.background,
                            disabledForegroundColor: isSending
                                ? Colors.white
                                : AppColors.background
                                    .withValues(alpha: 0.72),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: isSending
                              ? Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.center,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child:
                                          CircularProgressIndicator(
                                        strokeWidth: 1.8,
                                        color: Colors.white,
                                      ),
                                    ),
                                    const SizedBox(width: 7),
                                    Text(
                                      'Enviando reporte...',
                                      style: GoogleFonts.inter(
                                        fontSize: 7.8,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                )
                              : Text(
                                  'Enviar reporte',
                                  style: GoogleFonts.inter(
                                    fontSize: 8,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    detailController.dispose();
  }

  Future<void> _showShareDialog(BuildContext pageContext) async {
    await showGeneralDialog<void>(
      context: pageContext,
      barrierDismissible: true,
      barrierLabel: 'Compartir obra',
      barrierColor: Colors.black.withValues(alpha: 0.62),
      transitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        return SafeArea(
          child: Center(
            child: Material(
              color: Colors.transparent,
              child: Container(
                width: MediaQuery.of(dialogContext).size.width * 0.76,
                constraints: const BoxConstraints(maxWidth: 360),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                decoration: BoxDecoration(
                  color: _surface,
                  borderRadius: BorderRadius.circular(17),
                  border: Border.all(
                    color: _gold.withValues(alpha: 0.28),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.18),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'COMPARTIR OBRA',
                                style: GoogleFonts.cinzel(
                                  fontSize: 7.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.65,
                                  color: _accent,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                '¿Dónde deseas compartir?',
                                style: GoogleFonts.merriweather(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: _textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        InkWell(
                          onTap: () =>
                              Navigator.of(dialogContext).pop(),
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: _gold.withValues(alpha: 0.38),
                              ),
                            ),
                            child: Icon(
                              Icons.close_rounded,
                              size: 15,
                              color: _textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _shareOption(
                            label: 'W · WhatsApp',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _shareOption(
                            label: 'I · Instagram',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _shareOption(
                            label: 'X · X',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _shareOption(
                            label: '↗ · Enlace',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (
        dialogContext,
        animation,
        secondaryAnimation,
        child,
      ) {
        return FadeTransition(
          opacity: CurvedAnimation(
            parent: animation,
            curve: Curves.easeOut,
          ),
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.96, end: 1).animate(
              CurvedAnimation(
                parent: animation,
                curve: Curves.easeOutCubic,
              ),
            ),
            child: child,
          ),
        );
      },
    );
  }

  Widget _shareOption({
    required String label,
  }) {
    return InkWell(
      onTap: null,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(
          horizontal: 8,
          vertical: 11,
        ),
        decoration: BoxDecoration(
          color: _background,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: _gold.withValues(alpha: 0.34),
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
            fontSize: 7.4,
            fontWeight: FontWeight.w700,
            color: _textPrimary,
          ),
        ),
      ),
    );
  }

  Future<void> _showModerationSuccess({
    required String title,
    required String message,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: _surface,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: _gold.withValues(alpha: 0.24),
            ),
          ),
          icon: const Icon(
            Icons.check_circle_rounded,
            color: AppColors.accent,
          ),
          title: Text(
            title,
            textAlign: TextAlign.center,
            style: GoogleFonts.cinzel(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: _textPrimary,
            ),
          ),
          content: Text(
            message,
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 8,
              height: 1.45,
              color: _textSecondary,
            ),
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              style: FilledButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: AppColors.background,
              ),
              child: const Text('Entendido'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildReviewSection() {
    final reviews = _reviews;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (reviews?.busy == true) LinearProgressIndicator(color: _accent, backgroundColor: _gold.withValues(alpha: 0.16), minHeight: 2),
        if (reviews != null && reviews.error != null) ...[
          Text(reviews.error!, style: GoogleFonts.inter(color: _textSecondary, fontSize: 8)),
          TextButton(onPressed: reviews.busy ? null : () => unawaited(reviews.refresh()), child: Text('Recargar reseñas', style: GoogleFonts.inter(color: _accent, fontSize: 7))),
        ],
        AnimatedSize(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: _reviewEditorOpen
          ? _buildReviewEditor()
          : _hasReview
          ? _buildPublishedReview()
          : _buildReviewCallToAction(),
        ),
        if (_hasReview && !_reviewEditorOpen)
          TextButton(onPressed: reviews?.busy == true ? null : _deleteReview, child: Text('Eliminar mi reseña', style: GoogleFonts.inter(color: _accent, fontSize: 7))),
        for (final review in reviews?.reviews ?? const <SocialReview>[])
          if (!review.ownReview) _buildCommunityReview(review),
      ],
    );
  }

  Widget _buildReviewCallToAction() {
    return SizedBox(
      width: double.infinity,
      height: 38,
      child: OutlinedButton(
        onPressed: _reviews?.busy == true ? null : _openReviewEditor,
        style: OutlinedButton.styleFrom(
          foregroundColor: _textPrimary,
          side: BorderSide(
            color: _gold.withValues(alpha: 0.40),
          ),
          backgroundColor: _surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(9),
          ),
        ),
        child: Text(
          '★ Calificar y reseñar',
          style: GoogleFonts.inter(
            fontSize: 8,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildReviewEditor() {
    final canPublish =
        _draftRating > 0 && _reviews?.busy == false && _reviews?.loaded == true;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _gold.withValues(alpha: 0.24),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'TU CALIFICACIÓN',
            style: GoogleFonts.cinzel(
              color: _textPrimary,
              fontSize: 7.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 9),
          Row(
            children: List.generate(5, (index) {
              final value = index + 1;
              final selected = value <= _draftRating;

              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: InkWell(
                  onTap: () {
                    setState(() {
                      _draftRating = value;
                    });
                  },
                  customBorder: const CircleBorder(),
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey(
                      'review-star-$value-$_draftRating',
                    ),
                    tween: Tween<double>(
                      begin: 0.72,
                      end: 1,
                    ),
                    duration: const Duration(milliseconds: 190),
                    curve: Curves.easeOutBack,
                    builder: (context, scale, child) {
                      return Transform.scale(
                        scale: scale,
                        child: child,
                      );
                    },
                    child: Icon(
                      selected
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      color: _gold,
                      size: 23,
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _reviewController,
            minLines: 4,
            maxLines: 6,
            maxLength: 500,
            onChanged: (_) {
              setState(() {});
            },
            style: GoogleFonts.merriweather(
              color: _textPrimary,
              fontSize: 8.2,
              height: 1.45,
            ),
            decoration: InputDecoration(
              hintText: '¿Qué te pareció esta lectura?',
              counterText: '',
              filled: true,
              fillColor: _background,
              hintStyle: GoogleFonts.merriweather(
                color: _textSecondary,
                fontSize: 8,
              ),
              contentPadding: const EdgeInsets.fromLTRB(
                11,
                10,
                11,
                10,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(9),
                borderSide: BorderSide(
                  color: _gold.withValues(alpha: 0.34),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(9),
                borderSide: BorderSide(color: _gold),
              ),
            ),
          ),
          const SizedBox(height: 11),
          Text(
            'PRIVACIDAD DE LA RESEÑA',
            style: GoogleFonts.cinzel(
              color: _textPrimary,
              fontSize: 7.1,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 7),
          Container(
            height: 34,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: _background,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: _gold.withValues(alpha: 0.28),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _reviewPrivacyButton(
                    label: '🌐  Pública',
                    selected: _draftReviewIsPublic,
                    onTap: () {
                      setState(() {
                        _draftReviewIsPublic = true;
                      });
                    },
                  ),
                ),
                Expanded(
                  child: _reviewPrivacyButton(
                    label: _reviews?.ownReview?.visibility == ReviewVisibility.private ? '🔒  Solo yo' : '🔒  Privada',
                    selected: !_draftReviewIsPublic,
                    onTap: () {
                      setState(() {
                        _draftReviewIsPublic = false;
                      });
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: Text(
              _draftReviewIsPublic
                  ? 'Visible para todos los lectores.'
                  : (_reviews?.ownReview?.visibility == ReviewVisibility.private ? 'Visible solo para ti.' : 'Anonimo para todos los lectores.'),
              key: ValueKey(_draftReviewIsPublic),
              style: GoogleFonts.inter(
                color: _textSecondary,
                fontSize: 6.7,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '${_reviewController.text.length} / 500',
              style: GoogleFonts.inter(
                color: _textSecondary,
                fontSize: 6.2,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 36,
                  child: OutlinedButton(
                    onPressed: _reviews?.busy == true ? null : _cancelReviewEditing,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _textPrimary,
                      side: BorderSide(
                        color: _gold.withValues(alpha: 0.34),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                    child: Text(
                      'Cancelar',
                      style: GoogleFonts.inter(
                        fontSize: 7.3,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 36,
                  child: FilledButton(
                    onPressed: canPublish ? _publishReview : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: _accent,
                      disabledBackgroundColor:
                          _accent.withValues(alpha: 0.32),
                      foregroundColor: AppColors.background,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                    child: Text(
                      _hasReview
                          ? 'Guardar cambios'
                          : 'Publicar reseña',
                      style: GoogleFonts.inter(
                        fontSize: 7.3,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _reviewPrivacyButton({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(7),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? _deep : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            color: selected
                ? AppColors.background
                : _textPrimary,
            fontSize: 6.8,
            fontWeight: selected
                ? FontWeight.w700
                : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildPublishedReview() {
    final displayedUser = _reviewIsPublic
        ? widget.currentUsername
        : '@anonimo';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: _gold.withValues(alpha: 0.23),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: InkWell(
                  onTap: _reviewIsPublic
                      ? widget.onOpenOwnProfile
                      : null,
                  borderRadius: BorderRadius.circular(5),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 2,
                    ),
                    child: Text(
                      displayedUser,
                      style: GoogleFonts.inter(
                        color: _accent,
                        fontSize: 6.8,
                        fontWeight: FontWeight.w800,
                        decoration: _reviewIsPublic
                            ? TextDecoration.underline
                            : TextDecoration.none,
                        decorationColor: _accent,
                      ),
                    ),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 7,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: _background,
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(
                    color: _gold.withValues(alpha: 0.28),
                  ),
                ),
                child: Text(
                  _reviewIsPublic ? '🌐 Pública' : (_reviews?.ownReview?.visibility == ReviewVisibility.private ? '🔒 Solo yo' : '🔒 Privada'),
                  style: GoogleFonts.inter(
                    color: _textSecondary,
                    fontSize: 6,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 7),
              InkWell(
                onTap: _openReviewEditor,
                child: Text(
                  'Editar reseña',
                  style: GoogleFonts.inter(
                    color: _accent,
                    fontSize: 6.3,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Row(
            children: List.generate(5, (index) {
              return Icon(
                index < _rating
                    ? Icons.star_rounded
                    : Icons.star_border_rounded,
                color: _gold,
                size: 13,
              );
            }),
          ),
          const SizedBox(height: 8),
          Text(
            _reviewText,
            style: GoogleFonts.merriweather(
              color: _textPrimary,
              fontSize: 7.7,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCommunityReview(SocialReview review) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: _gold.withValues(alpha: 0.23)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(review.username ?? '@anonimo', style: GoogleFonts.inter(color: _accent, fontSize: 6.8, fontWeight: FontWeight.w800)),
          const SizedBox(height: 7),
          Row(children: List.generate(5, (index) => Icon(index < review.rating ? Icons.star_rounded : Icons.star_border_rounded, color: _gold, size: 13))),
          if (review.reviewText?.isNotEmpty == true) ...[
            const SizedBox(height: 8),
            Text(review.reviewText!, style: GoogleFonts.merriweather(color: _textPrimary, fontSize: 7.7, height: 1.45)),
          ],
        ],
      ),
    );
  }

  void _openReviewEditor() {
    if (_reviews?.loaded != true || _reviews?.busy == true) {
      _commentMessage('Las reseñas aún no están disponibles.');
      return;
    }

    setState(() {
      _draftRating = _rating;
      _draftReviewIsPublic = _reviewIsPublic;
      _reviewController.text = _reviewText;
      _reviewEditorOpen = true;
    });
  }

  void _cancelReviewEditing() {
    setState(() {
      _reviewEditorOpen = false;
      _draftRating = _rating;
      _draftReviewIsPublic = _reviewIsPublic;
      _reviewController.text = _reviewText;
    });
  }

  Future<void> _publishReview() async {
    final reviews = _reviews;
    if (reviews == null || reviews.busy || !reviews.loaded) return;
    final text = _reviewController.text.trim();
    final visibility = _draftReviewIsPublic
        ? ReviewVisibility.public
        : reviews.ownReview?.visibility == ReviewVisibility.private
            ? ReviewVisibility.private
            : ReviewVisibility.anonymous;
    final saved = await reviews.save(rating: _draftRating, text: text, visibility: visibility);
    if (!mounted) return;
    if (saved) setState(() => _reviewEditorOpen = false);
    if (reviews.error != null) _commentMessage(reviews.error!);
  }

  Future<void> _deleteReview() async {
    final reviews = _reviews;
    if (reviews == null || reviews.busy) return;
    final confirmed = await showDialog<bool>(context: context, builder: (context) => _socialDialog(context,
      title: 'Eliminar reseña',
      content: _socialDialogMessage('¿Quieres eliminar tu valoración y reseña?'),
      actions: [
        _socialDialogButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
        _socialDialogButton(primary: true, onPressed: () => Navigator.pop(context, true), child: const Text('Eliminar')),
      ],
    ));
    if (!mounted || confirmed != true) return;
    await reviews.delete();
    if (mounted && reviews.error != null) _commentMessage(reviews.error!);
  }
}
