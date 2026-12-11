import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/widgets/feedback/bm_alert.dart';
import 'package:spenticals/core/widgets/inputs/autocomplete_token.dart';
import 'package:spenticals/core/widgets/inputs/bm_otp_boxes.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The one input for emailed codes: a 6-digit one-time-code input drawn with [BmOtpBoxes]. One real (invisible) text field sits under the boxes, so
/// typing, the numeric keyboard, autofill and pasting a whole code (spaces and dashes are dropped, extra digits
/// ignored) all work. Screen readers get the field as [semanticLabel] and each box as "Digit n of 6".
class BmOtpInput extends StatefulWidget {
  const BmOtpInput({
    required this.controller,
    this.length = 6,
    this.label,
    this.semanticLabel = 'Verification code',
    this.errorText,
    this.hasError = false,
    this.onChanged,
    this.onSubmitted,
    this.enabled = true,
    super.key,
  });

  final TextEditingController controller;
  final int length;

  /// Visible heading above the boxes.
  final String? label;
  final String semanticLabel;

  /// Message under the boxes; also turns their borders to the danger colour.
  final String? errorText;
  final bool hasError;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool enabled;

  @override
  State<BmOtpInput> createState() => _BmOtpInputState();
}

class _BmOtpInputState extends State<BmOtpInput> {
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
    widget.controller.addListener(_refresh);
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    widget.controller.removeListener(_refresh);
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.controller.text;
    final values = List<String>.generate(
      widget.length,
      (i) => i < text.length ? text[i] : '',
    );
    final active = _focus.hasFocus
        ? (text.length < widget.length ? text.length : widget.length - 1)
        : null;
    final input = GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: widget.enabled ? _focus.requestFocus : null,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          BmOtpBoxes(
            values: values,
            activeIndex: active,
            hasError: widget.hasError || widget.errorText != null,
            semanticLabels: List<String>.generate(
              widget.length,
              (i) => 'Digit ${i + 1} of ${widget.length}',
            ),
          ),
          // The real input: invisible, but focusable/pasteable/accessible.
          Positioned.fill(
            child: Opacity(
              opacity: 0.01,
              child: Semantics(
                label: widget.semanticLabel,
                identifier: autocompleteIdentifierFor(const <String>[AutofillHints.oneTimeCode]),
                child: TextField(
                  controller: widget.controller,
                  focusNode: _focus,
                  enabled: widget.enabled,
                  autofillHints: const <String>[AutofillHints.oneTimeCode],
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  showCursor: false,
                  enableSuggestions: false,
                  autocorrect: false,
                  onChanged: widget.onChanged,
                  onSubmitted: widget.onSubmitted,
                  inputFormatters: <TextInputFormatter>[
                    _DigitsOnly(widget.length),
                  ],
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    isCollapsed: true,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    final error = widget.errorText;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (widget.label != null) ...<Widget>[
          Center(child: ExcludeSemantics(child: Text(widget.label!, style: context.bmText.label))),
          const SizedBox(height: 6),
        ],
        input,
        if (error != null) ...<Widget>[
          const SizedBox(height: 8),
          // Centred icon + 12 sp dangerText line under the boxes (UX-THEME-5), announced as an alert.
          BmAlert(
            message: error,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(Icons.error_rounded, size: 16, color: context.bm.dangerText),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(error,
                      style: TextStyle(color: context.bm.dangerText, fontSize: 12, height: 1.4)),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Keeps digits only and at most [max] of them, so a pasted "123 456" or "123-456" becomes 123456.
class _DigitsOnly extends TextInputFormatter {
  _DigitsOnly(this.max);

  final int max;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.length > max) digits = digits.substring(0, max);
    return TextEditingValue(
      text: digits,
      selection: TextSelection.collapsed(offset: digits.length),
    );
  }
}
