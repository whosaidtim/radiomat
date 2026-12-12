/// Schreibweise für Radiotext (Titel und Interpret).
enum RadioTextCase { original, upper, title }

extension RadioTextCaseLabel on RadioTextCase {
  String get label => switch (this) {
    RadioTextCase.original => 'Original (unverändert)',
    RadioTextCase.upper => 'Caps-Lock',
    RadioTextCase.title => 'First-Letter-Capslock',
  };
}

/// Label für die Sender-Überschreibung: `null` bedeutet „globale Einstellung".
String radioTextCaseLabel(RadioTextCase? mode) =>
    mode?.label ?? 'Global (aus Setup)';

/// Liest eine gespeicherte Schreibweise. Fehlende oder unbekannte Werte
/// bedeuten „nicht gesetzt" – die Globale Einstellung greift.
RadioTextCase? parseRadioTextCase(String? name) {
  if (name == null || name.isEmpty) return null;
  for (final mode in RadioTextCase.values) {
    if (mode.name == name) return mode;
  }
  return null;
}

bool _isLetter(String char) => char.toUpperCase() != char.toLowerCase();

String _capitalizeWords(String text) {
  return text.splitMapJoin(
    RegExp(r'\s+'),
    onNonMatch: (word) {
      if (word.isEmpty) return word;
      var index = 0;
      // Erstes Wortzeichen nach evtl. Satzzeichen groß schreiben.
      while (index < word.length && !_isLetter(word[index])) {
        index++;
      }
      if (index >= word.length) return word;
      return '${word.substring(0, index)}'
          '${word[index].toUpperCase()}'
          '${word.substring(index + 1)}';
    },
  );
}

/// Wendet die gewählte Schreibweise auf Titel/Interpret an.
/// `original` lässt den Text vollständig unverändert.
String formatRadioText(String text, RadioTextCase mode) {
  switch (mode) {
    case RadioTextCase.original:
      return text;
    case RadioTextCase.upper:
      return text.toUpperCase();
    case RadioTextCase.title:
      return _capitalizeWords(text);
  }
}
