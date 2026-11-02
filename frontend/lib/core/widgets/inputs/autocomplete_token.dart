import 'package:flutter/services.dart';

/// Prefix of the semantics identifier that carries the HTML `autocomplete` token to the web DOM (FE-053).
///
/// Flutter web's semantics layer owns the real `<input>` and hardcodes `autocomplete="off"` on it (except
/// `email`), ignoring `autofillHints`. `web/index.html` therefore reads `flt-semantics-identifier="bm-autocomplete:<token>"`
/// and applies the token to the input inside that node.
const String bmAutocompleteIdPrefix = 'bm-autocomplete:';

/// Maps the first recognised Flutter autofill hint to its HTML `autocomplete` token, or null.
String? autocompleteTokenFor(Iterable<String>? hints) {
  if (hints == null) return null;
  for (final hint in hints) {
    switch (hint) {
      case AutofillHints.username:
        return 'username';
      case AutofillHints.email:
        return 'email';
      case AutofillHints.name:
        return 'name';
      case AutofillHints.telephoneNumber:
        return 'tel';
      case AutofillHints.password:
        return 'current-password';
      case AutofillHints.newPassword:
        return 'new-password';
      case AutofillHints.oneTimeCode:
        return 'one-time-code';
    }
  }
  return null;
}

/// The semantics identifier for [hints] (null when there is nothing to expose).
String? autocompleteIdentifierFor(Iterable<String>? hints) {
  final token = autocompleteTokenFor(hints);
  return token == null ? null : '$bmAutocompleteIdPrefix$token';
}
