// PDF/UA-1 forbids a link in an artefact, and the header and footer are artefacts.
// Expect: a citation, a cross-reference, a footnote and a link in the furniture compile.
#let marks = [Alpha @entry @target#footnote[Hidden.] #link("https://example.org")[text]]
#set heading(numbering: "1")
#show: kit-page.with(header: marks, footer: marks)

= Target <target>

Body#footnote[First note.].

#context assert.eq(
  counter(footnote).final(),
  (1,),
  message: "a footnote of the header or the footer is counted",
)

#bibliography(
  bytes("entry:\n  type: book\n  title: Title\n  author: Ada\n  date: 2026\n"),
)
