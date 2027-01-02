import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/card_expiry.dart';
import '../../models/payment_card.dart';
import '../../state/payment_cards_provider.dart';
import '../../widgets/form_fields.dart';
import '../transfers/amount_sheet_parts.dart';

/// Opens the form to add a card, or to edit [existing].
/// Returns the saved card, or `null` when the student closes the form.
Future<PaymentCard?> showPaymentCardForm(
    BuildContext context, {
      PaymentCard? existing,
      required int existingCardsCount,
    }) {
  return showAmountSheet<PaymentCard>(
    context,
        (_) => PaymentCardFormSheet(
      existing: existing,
      existingCardsCount: existingCardsCount,
    ),
  );
}

class PaymentCardFormSheet extends ConsumerStatefulWidget {
  const PaymentCardFormSheet({
    super.key,
    this.existing,
    required this.existingCardsCount,
  });

  final PaymentCard? existing;
  final int existingCardsCount;

  @override
  ConsumerState<PaymentCardFormSheet> createState() =>
      _PaymentCardFormSheetState();
}

class _PaymentCardFormSheetState extends ConsumerState<PaymentCardFormSheet> {
  /// API fields that have their own input to show an error under.
  static const _inputFields = {'nickname', 'last_four', 'expiry'};

  final _formKey = GlobalKey<FormState>();
  late final _nickname = TextEditingController(text: widget.existing?.nickname);
  late final _lastFour = TextEditingController(text: widget.existing?.lastFour);
  late final _expiry = TextEditingController(text: widget.existing?.expiry);

  late String _brand = widget.existing?.brand ?? PaymentCard.brandVisa;
  late bool _isDefault =
      _defaultLocked || (widget.existing?.isDefault ?? false);

  bool _submitting = false;
  ApiException? _fieldError;
  String? _generalError;

  bool get _isEditing => widget.existing != null;

  /// The backend always keeps one default, so the only card has to be it.
  bool get _defaultLocked => _isEditing
      ? widget.existingCardsCount <= 1
      : widget.existingCardsCount == 0;

  @override
  void dispose() {
    _nickname.dispose();
    _lastFour.dispose();
    _expiry.dispose();
    super.dispose();
  }

  String? _validateNickname(String? value) {
    final length = value?.trim().length ?? 0;
    if (length == 0) return 'Enter a card nickname.';
    if (length < 2) return 'Use at least 2 characters.';
    if (length > 60) return 'Use at most 60 characters.';
    return null;
  }

  String? _validateLastFour(String? value) =>
      (value?.length ?? 0) == 4 ? null : 'Enter 4 digits.';

  String? _validateExpiry(String? value) {
    final expiry = value ?? '';
    if (!CardExpiry.isValid(expiry)) return 'Use MM/YY, e.g. 08/28.';
    if (CardExpiry.isExpired(expiry)) return 'This card has expired.';
    return null;
  }

  void _clearServerErrors([String? _]) {
    if (_fieldError == null && _generalError == null) return;
    setState(() {
      _fieldError = null;
      _generalError = null;
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _submitting = true;
      _fieldError = null;
      _generalError = null;
    });

    final cards = ref.read(paymentCardsProvider.notifier);
    final existing = widget.existing;
    try {
      final saved = existing == null
          ? await cards.addCard(
        nickname: _nickname.text.trim(),
        brand: _brand,
        lastFour: _lastFour.text,
        expiry: _expiry.text,
        isDefault: _isDefault,
      )
          : await cards.updateCard(
        existing.id,
        nickname: _nickname.text.trim(),
        brand: _brand,
        lastFour: _lastFour.text,
        expiry: _expiry.text,
        isDefault: _isDefault,
      );
      // The sheet may already be closing if the student dismissed it.
      if (!mounted || !ModalRoute.of(context)!.isCurrent) return;
      Navigator.of(context).pop(saved);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        if (error is ApiException &&
            error.fieldErrors.keys.any(_inputFields.contains)) {
          _fieldError = error;
        } else {
          _generalError = describeError(error);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(
            title: _isEditing ? 'Edit card' : 'Add funding card',
            subtitle: 'Only the last 4 digits are saved',
          ),
          const SizedBox(height: 20),
          const FieldLabel('Card nickname'),
          TextFormField(
            controller: _nickname,
            enabled: !_submitting,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            validator: _validateNickname,
            onChanged: _clearServerErrors,
            decoration: InputDecoration(
              hintText: 'Campus Debit',
              errorText: _fieldError?.fieldError('nickname'),
            ),
          ),
          const SizedBox(height: 16),
          const FieldLabel('Card network'),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [
              for (final brand in PaymentCard.supportedBrands)
                ButtonSegment(
                  value: brand,
                  label: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(PaymentCard.labelForBrand(brand)),
                  ),
                ),
            ],
            selected: {_brand},
            onSelectionChanged: _submitting
                ? null
                : (selection) => setState(() => _brand = selection.first),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: FieldLabel('Last 4 digits'),
                    ),
                    TextFormField(
                      controller: _lastFour,
                      enabled: !_submitting,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.next,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(4),
                      ],
                      validator: _validateLastFour,
                      onChanged: _clearServerErrors,
                      decoration: InputDecoration(
                        hintText: '4242',
                        errorText: _fieldError?.fieldError('last_four'),
                        errorMaxLines: 2,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: FieldLabel('Expiry (MM/YY)'),
                    ),
                    TextFormField(
                      controller: _expiry,
                      enabled: !_submitting,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      inputFormatters: [ExpiryInputFormatter()],
                      validator: _validateExpiry,
                      onChanged: _clearServerErrors,
                      decoration: InputDecoration(
                        hintText: '08/28',
                        errorText: _fieldError?.fieldError('expiry'),
                        errorMaxLines: 2,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              'Set as default funding card',
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 14.5,
                fontWeight: FontWeight.w500,
              ),
            ),
            subtitle: _defaultLocked
                ? Text(
              'Your first/only card is automatically set as default',
              style: TextStyle(color: palette.textMuted, fontSize: 12.5),
            )
                : null,
            value: _isDefault,
            onChanged: _defaultLocked || _submitting
                ? null
                : (value) => setState(() => _isDefault = value),
          ),
          AmountError(_generalError),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _submitting ? null : _submit,
            child: _submitting
                ? const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                color: Colors.white,
                strokeWidth: 2.5,
              ),
            )
                : Text(_isEditing ? 'Save changes' : 'Add card'),
          ),
        ],
      ),
    );
  }
}

/// Formats typed digits as `MM/YY`. The slash appears with the third digit,
/// so backspace never gets stuck on it.
class ExpiryInputFormatter extends TextInputFormatter {
  static final _nonDigits = RegExp(r'[^0-9]');

  static String _digits(String text) => text.replaceAll(_nonDigits, '');

  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue,
      TextEditingValue newValue,
      ) {
    var digits = _digits(newValue.text);
    if (digits.length > 4) digits = digits.substring(0, 4);
    final text = digits.length > 2
        ? '${digits.substring(0, 2)}/${digits.substring(2)}'
        : digits;

    // Keep the cursor after the same digit it was placed behind.
    var offset = newValue.selection.isValid
        ? _digits(newValue.selection.textBefore(newValue.text)).length
        : digits.length;
    if (offset > 2) offset++;

    return TextEditingValue(
      text: text,
      selection:
      TextSelection.collapsed(offset: offset.clamp(0, text.length).toInt()),
    );
  }
}