import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_colors.dart';
import '../../models/book_status.dart';

class ReadingStatusField extends StatefulWidget {
  const ReadingStatusField({
    super.key,
    required this.status,
    required this.onChanged,
    this.compact = false,
  });
  final BookStatus status;
  final bool compact;
  final FutureOr<void> Function(BookStatus) onChanged;
  @override
  State<ReadingStatusField> createState() => _ReadingStatusFieldState();
}

class _ReadingStatusFieldState extends State<ReadingStatusField> {
  bool busy = false;
  int revision = 0;
  Future<void> change(BookStatus? value) async {
    if (value == null || value == widget.status || busy) return;
    setState(() => busy = true);
    try {
      await widget.onChanged(value);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se pudo guardar el estado. Inténtalo nuevamente.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          revision++;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(vertical: widget.compact ? 10 : 12),
    child: DropdownButtonFormField<BookStatus>(
      key: ValueKey('${widget.status}:$revision'),
      initialValue: widget.status,
      isExpanded: true,
      style: widget.compact
          ? GoogleFonts.inter(fontSize: 11, color: AppColors.textPrimaryOf(context), fontWeight: FontWeight.w500)
          : TextStyle(fontSize: 13, color: AppColors.textPrimaryOf(context)),
      icon: widget.compact
          ? Icon(Icons.keyboard_arrow_down_rounded, size: 17, color: AppColors.goldOf(context))
          : null,
      dropdownColor: widget.compact ? AppColors.surfaceOf(context) : null,
      borderRadius: widget.compact ? BorderRadius.circular(12) : null,
      isDense: true,
      decoration: InputDecoration(
        labelText: busy ? 'Guardando estado…' : 'Estado de lectura',
        labelStyle: widget.compact
            ? GoogleFonts.inter(fontSize: 11, color: AppColors.textSecondaryOf(context))
            : null,
        floatingLabelStyle: widget.compact
            ? GoogleFonts.inter(fontSize: 10, color: AppColors.textSecondaryOf(context))
            : null,
        filled: true,
        fillColor: AppColors.surfaceOf(context),
        contentPadding: EdgeInsets.symmetric(
          horizontal: widget.compact ? 12 : 14,
          vertical: widget.compact ? 10 : 14,
        ),
        enabledBorder: widget.compact ? OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.goldOf(context).withValues(alpha: 0.4)),
        ) : null,
        focusedBorder: widget.compact ? OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.goldOf(context)),
        ) : null,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      items: BookStatus.values
          .map(
            (value) => DropdownMenuItem(value: value, child: Text(value.label)),
          )
          .toList(),
      onChanged: busy ? null : change,
    ),
  );
}
