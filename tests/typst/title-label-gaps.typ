// Expect: the author label is as far from its value as the date label is.
#let author = (
  name: [Ada <author>],
  url: none,
  orcid: none,
  email: none,
  photo: none,
  degrees: none,
  note: none,
  marks: (corresponding: none, equal: none, deceased: none),
  affiliations: (),
)
#kit-title-block(
  (title: [Title], authors: (author,), date: [Today <date>]),
  settings: (
    labels: (authors: [Author <author-label>], date: [Date <date-label>]),
  ),
)
#context {
  let gap(label, value) = (
    locate(value).position().y - locate(label).position().y
  )
  let (authors, date) = (
    gap(<author-label>, <author>),
    gap(<date-label>, <date>),
  )
  assert(
    calc.abs(authors.pt() - date.pt()) < 0.5,
    message: repr(authors)
      + " under the author label, "
      + repr(date)
      + " under the date label",
  )
}
