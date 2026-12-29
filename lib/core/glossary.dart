class GlossaryEntry {
  const GlossaryEntry(this.id, this.term, this.definition);
  final String id, term, definition; // one or two sentences
}

List<GlossaryEntry> get glossary =>
    const []; // STUB(counter-and-reference) // alphabetical by term
GlossaryEntry? glossaryById(String id) {
  for (final entry in glossary) {
    if (entry.id == id) return entry;
  }
  return null;
}
